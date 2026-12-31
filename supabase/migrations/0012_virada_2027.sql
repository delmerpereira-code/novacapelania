-- Virada para 2027. Pode ser executada mais de uma vez. Não apaga nada.
--
-- 1. A semana passa a ser identificada pela data da segunda-feira
--    (inicio_semana). O número da semana (coluna `semana`) se repete todo ano
--    e ainda parte ao meio a semana que atravessa o dia 1º de janeiro.
-- 2. O relatório anual soma os totais do sistema antigo
--    (decisoes_resumo_historico) com as visitas feitas a partir de
--    04/01/2027, dia em que este sistema entra em uso. Decisões com data
--    anterior já estão nos totais antigos e não contam de novo, mesmo que a
--    integração delas seja feita aqui.
-- 3. O arquivo guarda a data da visita, para o resumo de visitas continuar
--    contando as decisões depois do fechamento da semana.
begin;

-- Segunda-feira da semana de uma data
create or replace function inicio_da_semana(d date)
returns date
language sql
immutable
as $$ select d - (extract(isodow from d)::int - 1) $$;

alter table decisoes add column if not exists
  inicio_semana date generated always as (inicio_da_semana(data_visita)) stored;
alter table presenca add column if not exists
  inicio_semana date generated always as (inicio_da_semana(data)) stored;
alter table decisoes_arquivo add column if not exists data_visita date;
alter table decisoes_arquivo add column if not exists
  inicio_semana date generated always as (inicio_da_semana(data_visita)) stored;

drop index if exists decisoes_telefone_semana_uniq;
create unique index if not exists decisoes_telefone_inicio_semana_uniq
  on decisoes (telefone_normalizado, inicio_semana)
  where telefone_normalizado <> '';

alter table presenca drop constraint if exists presenca_membro_id_semana_key;
create unique index if not exists presenca_membro_inicio_semana_uniq
  on presenca (membro_id, inicio_semana);

create index if not exists decisoes_inicio_semana_idx on decisoes (inicio_semana);
create index if not exists decisoes_arquivo_inicio_semana_idx on decisoes_arquivo (inicio_semana);
create index if not exists decisoes_arquivo_visita_idx on decisoes_arquivo (equipe_id, data_visita);

create or replace view v_decisoes_stats with (security_invoker = on) as
select
  d.semana,
  extract(year from d.data_visita)::int as ano,
  extract(month from d.data_visita)::int as mes,
  d.equipe_id,
  d.sexo,
  d.quer_integracao,
  d.motivo_nao_integracao,
  coalesce(i.integrado, false) as integrado,
  i.integrador_id,
  d.data_visita,
  d.inicio_semana
from decisoes d
left join integracoes i on i.decisao_id = d.id
union all
select semana, ano, mes, equipe_id, sexo, quer_integracao, motivo_nao_integracao,
       integrado, integrador_id, data_visita, inicio_semana
from decisoes_arquivo;

-- Contagem pronta para os relatórios. Devolve um único valor json porque a API
-- corta em 1.000 linhas, e oito semanas de decisões passam disso.
create or replace function contagem_decisoes(p_de date, p_ate date)
returns jsonb
language sql
stable
set search_path = public
as $$
  select coalesce(jsonb_agg(to_jsonb(t)), '[]'::jsonb)
  from (
    select inicio_semana, sexo, quer_integracao, motivo_nao_integracao,
           integrado, integrador_id, count(*)::int as qtde
    from v_decisoes_stats
    where inicio_semana between p_de and p_ate
    group by 1, 2, 3, 4, 5, 6
  ) t
$$;

-- Decisões lançadas em uma visita, inclusive as já arquivadas
create or replace function contar_decisoes_visita(p_equipe_id uuid, p_data date)
returns integer
language sql
stable
set search_path = public
as $$
  select count(*)::int from v_decisoes_stats
  where equipe_id = p_equipe_id and data_visita = p_data
$$;

revoke all on function contagem_decisoes(date, date) from public, anon;
revoke all on function contar_decisoes_visita(uuid, date) from public, anon;
grant execute on function contagem_decisoes(date, date) to authenticated;
grant execute on function contar_decisoes_visita(uuid, date) to authenticated;

create or replace function arquivar_semana_fechada()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  total integer := 0;
  rec record;
begin
  if current_setting('request.jwt.claims', true) is not null and not auth_e_administrador() then
    raise exception 'apenas o administrador pode disparar o fechamento manualmente';
  end if;

  for rec in
    select d.id, d.semana, d.data_visita, d.equipe_id, d.sexo, d.quer_integracao,
           d.motivo_nao_integracao, i.integrador_id
    from decisoes d
    left join integracoes i on i.decisao_id = d.id
    where not d.quer_integracao or i.integrado
  loop
    insert into decisoes_arquivo (semana, ano, mes, data_visita, equipe_id, sexo,
      quer_integracao, motivo_nao_integracao, integrado, integrador_id)
    values (rec.semana, extract(year from rec.data_visita), extract(month from rec.data_visita),
      rec.data_visita, rec.equipe_id, rec.sexo, rec.quer_integracao,
      case when rec.quer_integracao then null else rec.motivo_nao_integracao end,
      rec.quer_integracao,
      case when rec.quer_integracao then rec.integrador_id end);
    delete from decisoes where id = rec.id;
    total := total + 1;
  end loop;

  return total;
end;
$$;

create or replace function relatorio_anual_completo(p_ano_ini integer, p_ano_fim integer)
returns table (ano integer, mes integer, qtde integer)
language sql
stable
security definer
set search_path = public
as $$
  with meses as (
    select g.ano, m.mes
    from generate_series(p_ano_ini, p_ano_fim) as g(ano)
    cross join generate_series(1, 12) as m(mes)
  ),
  vivo as (
    select v.ano, v.mes, count(*)::int as qtde
    from v_decisoes_stats v
    where v.data_visita >= date '2027-01-04'
      and v.ano between p_ano_ini and p_ano_fim
    group by v.ano, v.mes
  )
  select meses.ano, meses.mes, coalesce(hist.qtde, 0) + coalesce(vivo.qtde, 0)
  from meses
  left join vivo on vivo.ano = meses.ano and vivo.mes = meses.mes
  left join decisoes_resumo_historico hist on hist.ano = meses.ano and hist.mes = meses.mes
  order by meses.ano, meses.mes;
$$;

-- Totais mensais do sistema antigo (relatório Anual, conferido em 31/12/2026).
-- Dezembro de 2026 ainda muda até o fim do ano: ajustar no corte final.
insert into decisoes_resumo_historico (ano, mes, qtde) values
  (2025,1,4231),(2025,2,4049),(2025,3,3755),(2025,4,3685),(2025,5,3721),(2025,6,3538),
  (2025,7,3582),(2025,8,3655),(2025,9,3521),(2025,10,4044),(2025,11,3380),(2025,12,3174),
  (2026,1,3417),(2026,2,2762),(2026,3,3991),(2026,4,3921),(2026,5,3961),(2026,6,3435),
  (2026,7,3845),(2026,8,3883),(2026,9,3862),(2026,10,3837),(2026,11,3176),(2026,12,3252)
on conflict (ano, mes) do update set qtde = greatest(decisoes_resumo_historico.qtde, excluded.qtde);

commit;
