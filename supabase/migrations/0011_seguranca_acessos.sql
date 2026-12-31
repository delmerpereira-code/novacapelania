-- Restringe acessos do banco ao mínimo que o app usa. Pode ser executada mais
-- de uma vez sem problema. Não apaga nem altera nenhum dado.
begin;

-- 1. Sem login não se acessa nada. Login, troca de senha e criação de membro
--    passam pelas Edge Functions (service_role), que não dependem disto.
--    A página verificar.html (QR code do crachá, já abandonado) para de
--    funcionar de propósito.
revoke all on all tables in schema public from anon;
alter default privileges in schema public revoke all on tables from anon;

-- 2. Views respeitam as regras (RLS) de quem consulta e são só de leitura.
alter view v_aniversarios       set (security_invoker = on);
alter view v_decisoes_status    set (security_invoker = on);
alter view v_decisoes_stats     set (security_invoker = on);
alter view v_verificacao_membro set (security_invoker = on);

revoke all on v_aniversarios, v_decisoes_status, v_decisoes_stats, v_verificacao_membro
  from public, authenticated;
grant select on v_aniversarios, v_decisoes_status, v_decisoes_stats, v_verificacao_membro
  to authenticated;

-- 3. Em `membros`, o app só altera as colunas abaixo. senha_hash fica de fora:
--    só a Edge Function mudar-senha grava.
revoke insert, update, delete, truncate on membros from authenticated;
grant update (
  matricula, foto_url, nome_completo, nome_social, sexo, telefone, rg, email,
  declaracao_ministerio, lider_ga, um_com_deus, batizado, grupo, culto, senib,
  aniversario_mes, aniversario_dia, faz_integracao, ativo, observacoes, perfil,
  updated_at
) on membros to authenticated;

-- 4. Matrícula, perfil e situação só mudam pela liderança.
create or replace function proteger_campos_membro()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if current_user in ('anon', 'authenticated')
     and not coalesce(auth_e_lideranca(), false)
     and (new.perfil, new.ativo, new.matricula)
         is distinct from (old.perfil, old.ativo, old.matricula) then
    raise exception 'apenas a liderança pode alterar matrícula, perfil ou situação';
  end if;
  return new;
end;
$$;

drop trigger if exists membros_proteger_campos on membros;
create trigger membros_proteger_campos
  before update on membros
  for each row execute function proteger_campos_membro();

commit;
