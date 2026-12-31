
begin;
do $outer$
declare v_def text; v_lock text;
begin
 v_lock := ' perform 1 from private.academy_wallets where user_id=v_user for update;'||chr(10);
 v_def := pg_get_functiondef('private.check_academy_test_answer(integer,integer,integer,integer)'::regprocedure);
 v_def := replace(v_def,
   ' if v_user is null then raise exception ''Authentication required'' using errcode=''28000''; end if;'||chr(10),
   ' if v_user is null then raise exception ''Authentication required'' using errcode=''28000''; end if;'||chr(10)||v_lock);
 if position('academy_wallets where user_id=v_user for update' in v_def)=0 then raise exception 'Could not add lesson reward lock'; end if;
 execute v_def;

 v_def := pg_get_functiondef('private.claim_academy_reward(text,text)'::regprocedure);
 v_def := replace(v_def,
   ' if v_user is null then raise exception ''Authentication required'' using errcode=''28000''; end if;'||chr(10),
   ' if v_user is null then raise exception ''Authentication required'' using errcode=''28000''; end if;'||chr(10)||v_lock);
 if position('academy_wallets where user_id=v_user for update' in v_def)=0 then raise exception 'Could not add daily reward lock'; end if;
 execute v_def;

 v_def := pg_get_functiondef('private.reset_academy_learning_progress()'::regprocedure);
 v_def := replace(v_def,
   ' if v_user is null then raise exception ''Authentication required'' using errcode=''28000''; end if;'||chr(10),
   ' if v_user is null then raise exception ''Authentication required'' using errcode=''28000''; end if;'||chr(10)||v_lock);
 execute v_def;

 v_def := pg_get_functiondef('private.reset_academy_stats()'::regprocedure);
 v_def := replace(v_def,
   ' if v_user is null then raise exception ''Authentication required'' using errcode=''28000''; end if;'||chr(10),
   ' if v_user is null then raise exception ''Authentication required'' using errcode=''28000''; end if;'||chr(10)||v_lock);
 execute v_def;
end $outer$;
commit;
