---
name: brainstorming
description: "Explore an idea interactively: clarify intent, compare approaches, and converge on a direction."
disable-model-invocation: true
---

<!--
Adapted from the `brainstorming` skill in Superpowers v6.4.1
(https://github.com/obra/superpowers), Copyright (c) 2025 Jesse Vincent,
MIT License – see LICENSE in this directory.

Changes: reduced to the interactive conversation. Request classification,
approval gates, checklists, specs, and implementation steps removed.
-->

# Brainstorming

Explore the idea with the user in conversation. The outcome is a shared understanding they can recognize and correct. Don't implement anything while brainstorming.

- **Ground it.** Look at relevant code, docs, and history first, so you don't ask what you could look up.
- **Find the intent.** Establish what the user wants to accomplish, who it is for, and what success looks like. If they already said, reflect it back instead of asking again.
- **Ask one question at a time**, the one whose answer matters most next. Offer choices when the options are clear, and ask openly when they aren't.
- **Separate what they said from what you assumed**, and invite correction.
- **Compare real alternatives.** Lead with the one you recommend and why, and give the trade-offs. Include doing less, or nothing, when that is a serious option.
- **Challenge the idea.** Point out weak assumptions, unneeded features, and scope that should be split up.
- **Show visuals when the question is visual**, such as a layout or diagram. Use the built-in browser if available, otherwise ASCII.

When the direction is clear, summarize the decisions, the assumptions, and the open questions in chat. The user decides what happens next.
