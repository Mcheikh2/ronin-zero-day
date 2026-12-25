# Playing Ronin: Zero Day

You are the new analyst at the Inkwell Desk, a small incident-response office in Port Varrow, March 2031.
Ines Okafor runs the Desk and sends you cases. Each case is a client whose systems did something they
should not have. You get read-only copies of the machines in scope, the client's mail and chat, a case
clock and a deadline. You work out **what** happened, **how**, and **who**, and you file a report.

Naming a person the records do not support fails the case. "I can't tell who" is often the right answer.

## The desk

| Sheet | Shortcut | What it is for |
|---|---|---|
| Terminal | Ctrl+T | qsh, the workstation shell. Everything you read, search and tag goes through it. |
| Mail | Ctrl+M | Mail and chat from the cast. Some messages need a reply: they show numbered choices. |
| Evidence | Ctrl+E | The case file: every tagged line or file, sorted under WHO, HOW, WHAT. |
| Timeline | Ctrl+L | Tagged lines with a timestamp, in time order, with the gaps between them. |
| Report | Ctrl+R | The client's questions. Type or pick answers, ask Ines to review, file. |
| Cases | Ctrl+K | Your rank, reputation and the cases on offer. |
| Editor | Ctrl+D | The mission editor. |
| Guide | F1 | The field guide: commands, ciphers, rules. |

Ctrl+Tab brings the next sheet forward, Ctrl+W closes the front one, Esc opens the pause menu (or closes
the top menu). Sheets can be dragged by their title bar and resized from the corner. The status strip at
the top shows the case, the case time, the time left before the deadline and unread mail.

In Mail, Up and Down move through the messages and 1 to 4 pick a reply when the open message asks for one
(or click). In the terminal, Up and Down walk your history, Tab completes commands and paths, and Page
Up and Page Down scroll.

## The case clock

The clock moves only when you act: each command costs case minutes (shown in `help`), reading a new
message costs one, asking Ines to review your report costs thirty. Pausing costs nothing. The clock
matters because:

- messages and events arrive at set minutes, and some only after something you did;
- some files are **volatile**: a session list or a temporary file disappears at a set minute, as it would on
  a running machine (collect the most volatile evidence first);
- at the deadline the report is filed as it stands.

## The terminal

```
help [command]        ls [-l] [-a] [path]     cd [path]     pwd
cat [-n] file         head/tail [-n N] file   grep [-i] [-v] [-c] [-n] [-E] PATTERN [file...]
find [path] [-name GLOB] [-type f|d]          sort [-r] [-n] [-u] [-k N]   uniq [-c]   wc [-l]
cut -f LIST [-d DELIM]                        diff FILE1 FILE2              stat FILE    hash FILE...
decode SCHEME [KEY] [FILE]                    net [hosts|map]               connect HOST  disconnect
tag FILE[:LINE]...    untag E<n>    evidence    timeline    notes [add TEXT | del N]
mail [read N | reply N CHOICE]    report [answer ID TEXT | review | file]    whoami  date  history  clear
```

Commands chain with pipes (`grep auth /var/log/mail.log | cut -d " " -f 6 | sort | uniq -c`), and `>` or
`>>` saves output into your home folder on the workstation. `decode` knows `base64`, `hex`, `rot13`,
`caesar N` (or `caesar all` to see every shift), `vigenere KEY` and `xor HEXKEY`. `stat` shows owners,
times and document metadata; `hash` prints a file's SHA-256, which you can compare with a recorded one.

`net` lists the case's hosts. A host can be:

- **in scope**: `connect` opens a read-only copy;
- **by consent**: it opens only after its owner has agreed in writing (you have to ask);
- **out of scope**: it is someone else's (a bank, a personal phone). The Desk asks; it does not open.

## Evidence

`tag FILE:LINE` copies one line into the case file; `tag FILE` copies a whole file. Each item records the
host, path, line, SHA-256 and the case time it was taken. The report's questions each name the evidence
that supports them: a right answer counts in full only when that evidence is in the case file, and half
without it. Untag a mistake with `untag E3`.

## Replies and consequences

The cast write to you, and some messages ask you to decide: ring the bank now or wait, brief the staff or
not, let the client delete a suspicious file, talk to a reporter, give up a journalist's source. Each
reply can set flags in the case (and so change what happens next and which outcome you get) and move your
reputation. Some choices destroy evidence or leak information; some protect a person at a cost.

## Report, debrief and career

Answer the questions (in the Report sheet, or `report answer ID TEXT`; a choice can be answered with its
number), optionally ask Ines to review (twice per case, thirty minutes each: she tells you how many
answers are wrong, not which), then file. In the Report sheet filing asks for a second click; `report
file` in the terminal files at once. The debrief shows each finding, the score, the outcome and what
changed in your career.

- **Reputation** with three groups: clients, the City of Varrow and the press, each between -20 and +20.
- **Experience** and four ranks: Trainee (0), Examiner (80), Senior Examiner (200), Lead Examiner (360).
- **Offers**: the first case opens by itself; Low Tide and The Quiet Ward follow it; Ink and Source needs
  one of those two and the press's trust; Zero Day needs both and the rank of Examiner.
- **Failure**: a wrong accusation fails a case (and costs reputation). Two failed cases end the career.
- **Endings**: the last case, Zero Day, ends the career in one of six ways depending on your report, who
  you send it to and who trusts you by then.

Solved cases can be replayed from the Cases sheet as **practice** with a new seed: different addresses,
times, domains, keys and log noise, and nothing changes in your career. A new career asks for a seed;
the same seed and the same actions always give the same cases.

## Saving

The game autosaves every few actions, when a case closes and when you quit. The pause menu has three save
slots; each keeps a backup of the previous save, which you can load if a file is damaged. A save that is
damaged, cut short or from a newer version is refused with a message (see `SECURITY.md`). If the case
you had open was changed in the editor or removed since you saved, the career still loads and that case
is set aside; a red notice says so, and you can take the case again from Cases.

## Settings

Esc, then Settings: master, music and effects volume; windowed or fullscreen; resolution (1280x720,
1600x900, 1920x1080, 2560x1440); interface size (90 %, 100 %, 115 %, 130 %); the e-ink refresh flash; and
Ines's tutorial notes. Changes are saved at once to `settings.cfg` in the game's user folder.
