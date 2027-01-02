-- Restore server-side validation data for Step 6, Lesson 5.
-- The client lesson (module 0, lesson 4) has three four-choice mastery questions.
-- Correct answers are choice index 0 for all three questions, matching academy.js.

insert into private.academy_test_questions
 (module_id, lesson_index, question_index, correct_choice, choice_count)
values
 (0, 4, 0, 0, 4),
 (0, 4, 1, 0, 4),
 (0, 4, 2, 0, 4)
on conflict (module_id, lesson_index, question_index) do update
set correct_choice = excluded.correct_choice,
    choice_count = excluded.choice_count;
