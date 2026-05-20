---
name: grill-plan-custom
description: Interview the user relentlessly about an implementation plan in plans/{plan_name} until reaching shared understanding for every todo, resolving each branch of the decision tree.
---
Read the implementation plan from `plans/{plan_name}`. Identify parts/todos of implementation and their implemenation details given. Go over each and every aspect (each todo) of the implementation plan chronologically and confirm internal technical details from the user. After Details are confirmed regarding a part or todo, Explain each step and its internals(1. current situation or scanario, 2. root causes, 3. architecture fixes or changes, 4. summary of code changes or fixes, 5. Steps of architecture and code changes(if required), 6. Other (if required).) that it will take in order to complete that Todo (i want question to be written in a formatted manner)

For each todo:
1. Walk down each branch of the design tree, resolving dependencies between decisions one-by-one.
2. If a question can be answered by exploring the codebase, explore the codebase instead of asking the user.
3. Ask necessary technical questions using exactly the `askQuestions` (or `AskUserQuestion` / `ask_user`) tool. For each question, you MUST also provide your recommended answer.
4. After getting user answers, analyze and reason through them thoroughly.
5. Ask any follow-up questions regarding that part (todo) of the implementation using the question tool again.
6. Continue this strict loop (ask -> analyze -> follow-up -> analyze -> follow-up) until a shared understanding is reached regarding that specific part/todo.
7. Once technical details are finalized, use the `askQuestions` (or `AskUserQuestion` / `ask_user`) tool to present your execution plan for this todo. You MUST format this question clearly and include:
   - 1. Current situation or scenario
   - 2. Root causes
   - 3. Architecture fixes or changes
   - 4. Summary of code changes or fixes
   - 5. Steps of architecture and code changes (if required)
   - 6. Other (if required)
   At the end of this formatted breakdown, ask the user if they are satisfied with this approach or not and also give option to provide any custom responses, modifications, or their explicit approval.
8. ONLY after reaching a shared understanding and getting the user's satisfaction approval for the current todo's execution plan, move forward to the next todo and repeat the process till a shared understanding is reached and user's approval is got regarding all parts/todos. Then finalize the improved plan.