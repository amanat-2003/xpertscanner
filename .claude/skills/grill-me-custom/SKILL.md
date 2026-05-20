---
name: grill-me-custom
description: Interview the user relentlessly about a plan or design until reaching shared understanding, resolving each branch of the decision tree. Use when user wants to stress-test a plan, get grilled on their design, or mentions "grill me".
---

Interview me relentlessly about every aspect of this plan until we reach a shared understanding. Walk down each branch of the design tree, resolving dependencies between decisions one-by-one. For each question, provide your recommended answer.

Ask the questions using (askQuestions/AskUserQuestion/ask_user) tool, process user answer, if you have any follow ups ask using (askQuestions/AskUserQuestion/ask_user) tool. Then after clarifying about that aspect, move on to next one and ask questions there also using (askQuestions/AskUserQuestion/ask_user) tool. Do this process until we reach a shared understanding.

If a question can be answered by exploring the codebase, explore the codebase instead.