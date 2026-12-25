# Examples

## `ex_regatta_board.json`: The Regatta Board

A small practice case, written to show the mission format (`docs/MISSION_FORMAT.md`) in one file:

- two hosts in scope and one out of scope (a personal phone the Desk must not touch);
- seeded variables: an outside address from `203.0.113.0/24`, two times, a Caesar shift, and a note
  encoded with that shift;
- logs with seeded noise, sorted by time;
- a chat with a branching reply (copy the changed file first, or wait) that changes the outcome;
- four evidence items, four questions (text, time, choice, and a fatal accusation question), four outcomes;
- a walkthrough that reaches the best outcome.

The story: the night after the spring regatta, a winning time on the rowing club's results board was
changed under the timer's account while the timer was at the club dinner. An account name is not a
person.

### Playing it

1. Start the game, choose **Mission editor** on the title screen (or press Ctrl+D on the desk).
2. Open the **JSON** tab, paste the whole file into the text box and press **Import this text**.
3. Press **Validate**, then **Save**, then **Play as practice**.

Or copy the file into the `missions` folder of the game's user folder (see the README's Configuration
section) and restart the game: it appears in the editor's "Open a mission as a template" list and on
the Cases sheet as a practice case.

User missions never change the career: they are always practice.

### Checked by a test

`tests/test_editor.gd` (`test_example_missions_validate_and_play`) loads every `.json` file in this folder,
runs the editor's full validation on it (schema, builds on seeds 1-3, its walkthrough on each seed), checks
that it is named after its id, and plays it as a practice case through a `Session` to its expected outcome.

`tests/test_ui.gd` (`test_editor_round_trip_from_the_title`) also follows "Playing it" on the game's own screens
(run headless): it puts this file's text in the editor's JSON tab, imports it, validates and saves it, and plays it as
practice to its best outcome. It also checks that broken JSON is refused with a message.
