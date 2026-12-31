
begin;
delete from private.academy_test_questions q
using private.academy_modules m
where q.module_id=m.module_id and q.lesson_index>=m.lesson_count;

do $outer$
declare v_def text;
begin
 v_def := pg_get_functiondef('private.check_academy_test_answer(integer,integer,integer,integer)'::regprocedure);
 v_def := replace(v_def,
   'or p_module_id not between 0 and 23 or p_lesson_index<0 or p_question_index<0 or p_choice_index<0 then',
   'or p_module_id not between 0 and 23 or p_lesson_index<0 or p_question_index<0 or p_choice_index<0'||
   ' or not exists(select 1 from private.academy_modules where module_id=p_module_id and p_lesson_index<lesson_count) then');
 if position('p_lesson_index<lesson_count' in v_def)=0 then
   raise exception 'Could not add lesson index validation';
 end if;
 execute v_def;
end $outer$;
commit;
