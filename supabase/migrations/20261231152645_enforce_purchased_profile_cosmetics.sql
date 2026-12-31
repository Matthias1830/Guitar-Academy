
begin;
do $outer$
declare v_def text;
begin
 v_def := pg_get_functiondef('private.persist_academy_state(uuid)'::regprocedure);
 v_def := replace(v_def,
$old$'learningStartModule',v_wallet.learning_start_module$old$,
$new$'learningStartModule',v_wallet.learning_start_module,
   'activeTheme',case v_state->>'activeTheme'
     when 'ocean' then case when 'theme-ocean'=any(v_wallet.purchased_rewards) then 'ocean' else 'default' end
     when 'ember' then case when 'theme-ember'=any(v_wallet.purchased_rewards) then 'ember' else 'default' end
     when 'violet' then case when 'theme-violet'=any(v_wallet.purchased_rewards) then 'violet' else 'default' end
     when 'midnight' then case when 'theme-midnight'=any(v_wallet.purchased_rewards) then 'midnight' else 'default' end
     when 'sunburst' then case when 'theme-sunburst'=any(v_wallet.purchased_rewards) then 'sunburst' else 'default' end
     when 'neon' then case when 'theme-neon'=any(v_wallet.purchased_rewards) then 'neon' else 'default' end
     when 'platinum' then case when 'theme-platinum'=any(v_wallet.purchased_rewards) then 'platinum' else 'default' end
     else 'default' end,
   'equippedTitle',case v_state->>'equippedTitle'
     when 'Riff Maker' then case when 'title-riff'=any(v_wallet.purchased_rewards) then 'Riff Maker' else '' end
     when 'Songwriter' then case when 'title-songwriter'=any(v_wallet.purchased_rewards) then 'Songwriter' else '' end
     when 'Stage Ready' then case when 'title-stage'=any(v_wallet.purchased_rewards) then 'Stage Ready' else '' end
     when 'Session Guitarist' then case when 'title-session'=any(v_wallet.purchased_rewards) then 'Session Guitarist' else '' end
     when 'Virtuoso' then case when 'title-virtuoso'=any(v_wallet.purchased_rewards) then 'Virtuoso' else '' end
     when 'Guitar Legend' then case when 'title-legend'=any(v_wallet.purchased_rewards) then 'Guitar Legend' else '' end
     else '' end$new$);
 if position('activeTheme' in v_def)=0 or position('equippedTitle' in v_def)=0 then
   raise exception 'Could not add server-side equipped reward validation';
 end if;
 execute v_def;
end $outer$;
commit;
