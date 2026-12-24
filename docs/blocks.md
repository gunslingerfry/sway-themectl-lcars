# Blocks

The sidebar and its blocks: cards and pinning, blocks on the top and bottom strips, the todo and agents blocks, readouts of your own, and how to write a block.

## The sidebar

The blocks you can list in `modules.json` (see [The sidebar layout](make-it-yours.md#the-sidebar-layout)):

| Block | Shows |
|---|---|
| `meters` | CPU, memory, and temperature meters. A temperature that cannot be read is left out. Click one for its graph. `meters:cpu`, `meters:mem`, or `meters:temp` shows that one meter. Two more are shown only when named: `meters:gpu`, the GPU's use, and `meters:load`, the load average and the uptime; see [The GPU and load meters](#the-gpu-and-load-meters). |
| `net` | Network traffic. |
| `weather` | The weather block. Click it for the next 24 hours. Hidden without `curl`. |
| `disks` | Mounted filesystems and their use. Click to switch between percent and size. |
| `audio` | The default output. A click makes the next output the default and moves every stream to it, except those that feed a combined output's own devices. |
| `spectrum` | A spectrum of what is playing. Hidden without `cava`, and while cava cannot run, for example without PipeWire; it is tried again every 30 seconds. |
| `notify` | The unread notification count. Click it for the centre. |
| `privacy` | What is using the microphone, a camera, or the screen, in the warning colour. Shown only while something is. See [The privacy block](#the-privacy-block). |
| `tray` | Status-notifier icons. A right click opens an icon's menu. A submenu starts closed, and a click on its row opens and closes it. A menu taller than half the screen scrolls, and fades at the edge that hides rows. |
| `actions` | The buttons. |
| `battery` | The battery: a meter of the charge, with the time left, or until it is full. A click opens a card with the rest. It is part of the `away` layout. Hidden without a laptop battery. |
| `bluetooth` | The Bluetooth adapter and its connected devices. A click opens `blueman-manager`. Hidden without an adapter. In no layout by default. |
| `awake` | Keeps the screens from going idle while it is on. A click turns it on or off, and a right click steps through time limits. In no layout by default. See [The awake block](#the-awake-block). |
| `readout:<name>` | Your own readout. A click or the wheel runs its command again, with the button in its environment. |
| `agents` | Claude Code's sessions and what each is doing. Hidden without `claude`. In no layout by default. See [The agents block](#the-agents-block). |
| `todo` | The count of open items on your to-do list, and the item you marked to show. Click it for the list. See [The todo block](#the-todo-block). |
| `units` | Failed systemd units, the system's and yours: how many, and their names. Shown only while one has failed. A click asks again. In no layout by default. See [The units block](#the-units-block). |
| `timer` | Two countdowns: the time left, and a meter of the share left. Its length is set in the block. In no layout by default. See [The timer block](#the-timer-block). |
| `stopwatch` | A count upwards: the time counted, and a meter that fills once a minute. In no layout by default. See [The stopwatch block](#the-stopwatch-block). |
| `backlight` | The screen's brightness, in per cent, with a meter. The wheel changes it. Hidden without a backlight device, as on most desktops. In no layout by default. See [The backlight block](#the-backlight-block). |
| `windows`, `windows:list` | The open windows, an icon each, and a click goes to one; or the active window, and a click opens a card that lists them all. Shown only while a window is open. In no layout by default. See [The windows block](#the-windows-block). |
| `updates` | How many package updates wait. While some of them fix a security issue it turns the urgent colour and says how many. A click opens a card that lists them, looks again, and starts an upgrade in a terminal. Hidden without `checkupdates` or a command of your own. In no layout by default. See [The updates block](#the-updates-block). |
| `phone` | A phone paired through KDE Connect: its name, its battery in per cent, with a meter, a mark while it charges, and how many notifications wait on it. A click opens a card that rings it, pings it, locks it, sends it the clipboard, opens its files, shows its notifications, and plays, pauses, or skips what it plays. Hidden without `kdeconnect-cli`. In no layout by default. See [The phone block](#the-phone-block). |
| `pipelines` | Your GitLab CI pipelines: how many run and how many failed, in the alert colour while one has failed. A click opens a card of them. Hidden without `glab`. In no layout by default. See [The pipelines block](#the-pipelines-block). |
| `cascade:procs`, `cascade:counters` | A process list, or counters (load, uptime, and GPU rows when an `amdgpu` card is found). |
| Any other name | A block of your own: see [A block of your own](#a-block-of-your-own). |

A hidden block, or one the height fit drops, polls nothing until it shows again.

### Blocks side by side

A row in `modules.json` gives each of its blocks half the sidebar's width, or less in a row of three. The single meters, `notify`, `audio`, `tray`, `todo`, `agents`, `awake`, `timer`, and a readout suit a half. `weather`, `net`, and `disks` work there but cut more of their text short, `actions` wraps its buttons onto more lines, and the lists of `cascade` want the whole width. A block too wide for its place is cut at its edge.

### Blocks that go quiet

Mark an entry in `modules.json` with a trailing `~`, as in `"bluetooth~"`, and its block leaves the sidebar while it has nothing worth showing, and comes back as soon as it has. While it is out it takes no room, a row gives its width to the others, and the blocks after it move up and take its colour. It leaves only after it has had nothing to show for 5 seconds, so that one that comes and goes does not make the sidebar jump; the `quiet.after` token sets the seconds. When the frame starts or the layout changes, a block with nothing to show is left out at once. Without the `~`, a block shows as it always has.

What counts as nothing to show:

- `notify`: no notifications waiting.
- `todo`: no open items.
- `tray`: no icons.
- `bluetooth`: the adapter off, or nothing connected.
- `agents`: no sessions, and no trouble getting the list.
- `awake`: off.
- `timer`: idle.
- `stopwatch`: idle.
- `battery`: on mains, and charged to 95% or more.
- `net`: no link.
- `weather`: no reading since the frame started or the location changed.
- `audio`: muted, or no output device.
- `phone`: no phone reachable.
- `pipelines`: nothing under way and nothing failed; it shows while glab is not signed in.
- `privacy`, `units`, and `windows`: the same as when they leave the sidebar by themselves.
- `updates`: nothing waiting, or no count yet.
- `meters`, `disks`, `actions`, `spectrum`, `backlight`, `cascade`, and readouts: never.

While they are out, `net`, `weather`, `agents`, and `phone` go on asking, to learn when to come back. `slots fit` gives a block marked `~` a `quiet` that is true while it is out.

### Pinning a card

A block's card, such as the calendar, the weather, the todo list, the agents, or a meter's graph, closes at a click elsewhere or after a while. To keep one, click the pin on the small tab that stands on the card's top edge, or drag the card away by that tab:

- A pinned card stays until you click its pin again or its block; either closes it at once. It no longer closes by itself, and a click elsewhere goes to whatever is under it.
- Drag it by its bracket or pipe to anywhere on the desktop, across to another screen too, where it shows the same. Over the seam between two screens, each draws its part. The next time it opens, it stands beside its block again.
- Several can be pinned at once, and a pinned card stays when you open another.
- It sits above ordinary windows and below fullscreen ones. `"popups": { "pinned_layer": "overlay" }` in your `tokens.json` keeps it above fullscreen windows too.
- Pins and positions last until the frame restarts.

From a shell or a key binding:

```sh
qs ipc -c lcars call popups pin agents      # clock, weather, todo, agents, windows, or meters
qs ipc -c lcars call popups pin meters      # the meter's card that is open, or with none open, the first meter's
qs ipc -c lcars call popups unpin agents
qs ipc -c lcars call popups pinned          # the pinned cards, as a JSON list
qs ipc -c lcars call popups move agents 2400 200    # a pinned card's top left, in the desktop's coordinates
qs ipc -c lcars call popups where agents    # JSON: pinned, moved, and the card's box on each screen that shows it
```

The desktop's coordinates are those `swaymsg -t get_outputs` gives each screen. Asked for a place that no screen covers, or one too near a sidebar or bar that the theme keeps cards clear of, the card takes the nearest place allowed. A screen that goes away leaves the card on one that remains.

The frame also has a clock card, a PWR block that opens the power menu, a workspace indicator, a now-playing block and a binding-mode block in the bar, and a memorial card, `qs ipc -c lcars call tribute open`.

The IPC targets that show and hide something call that `open` and `close`, because `qs ipc` reads `show` as a command of its own.

## Blocks on the strips

The bar along the top of a screen and the one along the bottom can hold blocks too. A block on a strip is one line high and one sidebar wide: it shows its label and reading, or its icons. Rest the pointer on it and it opens to its sidebar form over the desktop, down from a top strip and up from a bottom one. A click opens its card, as in the sidebar.

![The top strip of a screen in lcars with three blocks on it, and the CPU meter opened below the strip to its sidebar form](../pictures/strip-blocks.jpg)

Every strip is empty until you put something on it. Name the blocks in `modules.json`, in the notation of [the sidebar layout](make-it-yours.md#the-sidebar-layout), or [pull them there](#pulling-a-block-between-the-sidebar-and-the-strips) with the pointer.

```json
{
  "left-top": ["meters:cpu", "meters:mem"],
  "left-bottom": ["updates~", "todo"],
  "right-top": ["notify"]
}
```

### What each list is for

Each screen has a list for its top strip and one for its bottom strip, named for the screen and the edge:

| List | The strip of |
|---|---|
| `left-top`, `left-bottom` | The leftmost screen. |
| `right-top`, `right-bottom` | The rightmost screen. |
| `middle-top`, `middle-bottom` | Every screen between those two, which share the lists. |
| `away-top`, `away-bottom` | A lone screen. |

The blocks stand at the end of the strip that is away from its title, or from the registry on the bottom, and the first in the list is the one nearest the strip's long middle bar. A row (`"a+b"` or `["a", "b"]`) is taken as its blocks one after the other. `-`, `?`, `~`, and `:name` mean what they do in the sidebar. A strip list that is not in the file is empty.

A block is left out of a strip, and the log says so once (`qs log -c lcars`), in two cases:

- The same screen's sidebar lists it too: it stays in the sidebar. A block counts as listed when the sidebar names it with the same argument, or when either of the two has none, so `meters` in the sidebar holds `meters:cpu` on the strip, while `readout:load` and `readout:temp` are two blocks. `meters` does not hold `meters:gpu` or `meters:load`, which it does not show.
- It is not made for a strip. These are `spectrum` and `cascade`.

### A full strip

A strip holds what its room allows: the room the rest of the strip leaves, less 320 px that the title, or the registry, keeps, and less the marker's place. Each block takes a sidebar width and a little grout. When the list needs more, the blocks marked `?` go first, the last of them first, and then the last of the others. A block that does not fit is not shown, and `slots fit` says which, as it does for a sidebar:

```sh
qs ipc -c lcars call slots fit left-top
```

### The one line

What a block shows on its piece of the strip:

| Block | One line |
|---|---|
| `meters:cpu`, `meters:mem`, `meters:temp`, `meters:gpu`, `meters:load`, `battery`, `backlight`, `timer`, `stopwatch`, `phone`, `awake`, a readout shaped as a meter | Its name and reading, and a level bar. On `awake` the bar is the time left of its limit. |
| `meters` with no argument | The readings of all its meters on one line, with no bar. |
| `notify`, `todo`, `net`, `weather`, `updates`, `units`, `pipelines`, `bluetooth`, `privacy`, a readout of any other shape | Its label and value, such as `NOTIFY 3 DND` or `TASKS 2`. |
| `audio` | Its label and value, and the volume as a bar, with none while it is muted. |
| `agents` | `AGENTS 2, 1 WAITING`. |
| `disks` | The fullest mount and its use, and a bar. |
| `tray`, `actions`, `windows` | Their icons. |

Text that does not fit is cut with an ellipsis. A piece takes its block's colour while the block has one of its own, so a block gone to the warning colour or the alert colour shows it on the strip. The hairline theme draws a piece as a chip: a wash of its colour, bright strokes all round, and a heavier, larger label, so that it is not taken for a piece of the frame.

The pointer must rest on a piece for a moment before it opens, so that crossing a strip opens nothing, and the form closes a moment after the pointer leaves. It stays open while a card it opened is open and not pinned. One block is open at a time on a screen. It is drawn on the frame and covers the windows under it for as long as it is open. A click on a piece opens the form at once and goes on to the block, and the wheel goes on to the block without opening anything.

### A block of your own on a strip

A block of your own needs nothing to stand on a strip: one built on `ValueBlock` shows its label and its value, and one built on `Block` shows its name from the list. Three members make its piece say more. The strip reads each by name, so a block that lacks one only shows less:

- **`line`**, a string. The text of the piece, in place of the label and value.
- **`level`**, a number from 0 to 100, or `NaN` for no bar. A level bar beside the text.
- **`lineItem`**, an item of the block. The piece shows the top of it, one bar high, instead of any text. `tray`, `actions`, and `windows` use it for their icons.

```qml
readonly property string line: label + " " + Math.floor(seconds / 3600) + " H"
readonly property real level: Math.min(100, seconds / 864)   // a day is full
```

A block built on `MeterCell`, the sidebar's meter cell, has `line` and `level` already: its name and reading, and the `level` it is given. Give a block of your own a `level` of 0 to 100 and not 0 to 1. The strip draws the form that is open from the block as it is in the sidebar, so nothing else is needed for that.

### Pulling a block between the sidebar and the strips

Press a block in the sidebar, pull it to a strip, and let go: it stands there, one line high. Pull it back the same way. A block also moves along a strip, up and down a sidebar, and to the other screen's sidebar or strip. It works on a block in a sidebar, on a piece in a strip, and on the form that is open.

- **A press that moves less than 8 px is a click.** It opens the card as always. Pulling a pinned card by its tab works as it did.
- **While you pull,** a one-line piece of the block follows the pointer, on whichever screen it is, and the block's old place stays, dimmed. A pulled block shows as text, never as icons, even `tray`, `actions`, and `windows`.
- **Where it may go** lights up: every sidebar, and every strip with room for one more block that the block is made for. Over one of them a gap opens where the block would stand: before the first block whose middle the pointer has passed.
- **Letting go anywhere else,** or pressing the right button while you pull, puts it back and changes nothing.
- **A full strip** does not light up and takes nothing. Nor does any strip take `spectrum` or `cascade`, or a block that its screen's sidebar would still list.
- **A block stands once on a screen.** A block put on a strip leaves the strips of that screen wherever else they list it, and a block pulled out of a sidebar leaves the strips of that screen too, where the sidebar had kept it out.
- **A row** that you pull a block out of keeps the others. A block is dropped between rows, never into one.
- **The block keeps** its marks (`~`, `?`) and its argument.
- **A pull closes** an open form and a card that is not pinned, since they would hang from a block that has left.

The change is saved as you let go. It goes to your `modules.json`, the file that `slots toggle` and `slots order` write, so a reload keeps it: `~/.config/sway-themectl/lcars/modules.json`, or, under a theme that ships layouts of its own such as `hairline`, that theme's directory of the overlay. Every list the move changes is written together, other keys in the file are kept, and a strip list is saved only while it holds something, so a strip that the file does not list is empty. A block that goes to another list starts again there, as at a reload, and if it is a meters block whose card was pinned, the card opens again on it, on whichever screen it went to. A block moved within its list, and every other block, carries on as it was.

From a shell:

```sh
qs ipc -c lcars call slots move todo left right-top ""    # to the end of right-top
qs ipc -c lcars call slots move meters:mem left-top left 0 # before the first entry of left
```

The arguments are the block as `slots toggle` names it, the list it is in, the list it goes to, and the place there: the index of an entry, counted as the list stood before the move, or `""` for the end. The call needs all four. It prints nothing when it worked, and says why when it did not: a strip that is full, a block not made for a strip, a block that the sidebar of the strip's screen would still list, or a block that is not there. A move that changes nothing is not saved.

### The marker

Each strip has a small marker after its last block, at the end away from the title or registry, where a new block would go, so that an empty strip shows where blocks may go. It is drawn in the theme's own style and in the ink of its text: two brackets in `lcars` and the themes that follow it, corner ticks with a fine cross between them in `hairline`, and a closed duct mouth in `lcars-borg`. While you pull, it grows into an outline of the whole strip, and every sidebar is outlined too.

### The tokens

In your `tokens.json`, as in [Tokens](make-it-yours.md#tokens):

| Token | What it does |
|---|---|
| `strip.open_after` | The seconds the pointer must rest on a piece before its form opens. The default is 0.15. |
| `strip.close_after` | The seconds after the pointer has left before the form closes. The default is 0.3. |
| `strip.marker` | `small` (the default), a marker that is always there; `pull`, an outline shown only while you pull; or `off`, no marker and no outline. Another value is taken as `small`. |

## The GPU and load meters

Two meters of the `meters` block are shown only when you name them, so that a plain `meters` stays CPU, MEM, and TEMP:

```json
{ "left": [["meters:cpu", "meters:mem"], ["meters:gpu", "meters:load"], "meters:temp", "net", "weather", "todo", "cascade:procs"] }
```

![The GPU and load meters side by side in lcars, and the GPU's card open on its TEMP tab](../pictures/gpu-load.jpg)

**`meters:gpu`** shows how busy the GPU is, in per cent. The card reports only a moment at a time, so the frame asks it five times a second and shows the mean of the last two seconds. It reads only while the meter or its card is shown, and never wakes a card that its driver has put to sleep: a sleeping card counts as idle. Only the `amdgpu` driver is read; with several such cards it reads the one with the most memory of its own. Without one, as with an NVIDIA or Intel GPU, the meter is not shown; a [readout](#your-own-readout-block) can show such a GPU instead.

Its card has three tabs, USAGE, TEMP, and MEMORY, each with its graph of the last ten minutes, and its reading now, lowest, highest, and on average:

- **USAGE** in per cent.
- **TEMP**, the card's edge temperature, in degrees. The critical rule is the card's own limit, where the driver gives one, and the warning rule 10 degrees below it; without a limit they are those of the CPU's temperature, 85 and 95.
- **MEMORY**, its own memory in use, in GiB, up to all of it.

Under the graph, every tab lists the memory in use of the total and the two temperature rules. All three graphs fill from the moment the meter shows, so a tab you open later has its past. The tab you choose stays for as long as the frame runs, on every screen and when the card is pinned or moved. Click a tab, or, once you have clicked the card so that it has the keyboard, press Left and Right.

**`meters:load`** shows the one-minute load average, as in `LOAD 2.4`, and, where the cell has room, the uptime in short under it or beside it: `UP 6 D`, `UP 5 H`, or `UP 12 MIN`. Its bar runs from 0 to twice the number of CPU threads; past that it stays full and the number keeps counting. Its colour follows the five-minute average, so that a short burst does not change it: the warning colour from as many as there are threads, the urgent colour from twice that. On Linux the load also counts tasks that wait for a disk or a mount, so a stalled network share can raise it while the CPU is idle. Its card has the graph with both rules, and under it the 1, 5, and 15 minute averages, the number of threads, the uptime, and the time the machine started.

Two tokens move its colours, in multiples of the CPU threads, in your `tokens.json` as in [Tokens](make-it-yours.md#tokens):

```json
{ "load": { "warn": 1.5, "critical": 3 } }
```

`load.warn` (default 1) is where the warning colour starts, and `load.critical` (default 2) both where the urgent colour starts and the top of the bar.

From a shell, `qs ipc -c lcars call meters open gpu` opens the GPU's card, and `open load` the load's, as `open cpu`, `mem`, and `temp` open theirs.

## The battery block

On a laptop the `battery` block shows the charge as a meter, and beside its label the charge and the time left, as in `BATT 62% 3:07`; while it charges the time is the time until full, as in `+0:45`. On battery the block turns to the warning colour below 20% and to the urgent colour below 10%.

A click opens its card, which you can pin like any other. It shows what is known of the battery, each line only where the machine reports it:

- what it is doing, and the rate in watts at which it drains or charges;
- the energy it holds and its capacity, in watt-hours;
- its health: today's capacity against what it held when new;
- the charge limits, where the machine has them, with the upper one marked on the meter;
- charge cycles, voltage, and the cell's chemistry and model;
- what is plugged in, and for a USB supply the watts it offers;
- the power profile, where `power-profiles-daemon` is running: the one in force is lit, and a click on another chooses it;
- the charge of other devices that report one, such as a mouse or a headset.

A laptop with two batteries is shown as one: the capacities are added, and a figure that differs between the two, such as cycles, is left out.

The charge, the times, and the rate come from UPower. The rest, health included, is read from `/sys/class/power_supply` by `lcars/bin/lcars-power`, which prints it as JSON if you want it for something else; it never reads a battery's serial number.

```sh
qs ipc -c lcars call battery toggle     # the card, open or shut
```

## The privacy block

![The privacy block in lcars, hairline, and lcars-borg, with the microphone, a camera, and the screen in use: at full width, and beside notify, which lcars-borg stacks](../pictures/privacy.jpg)

`privacy` names what is in use, `MIC`, `CAM`, or `SCREEN`, and under it the programs using each, all in the theme's warning colour. It takes no room while nothing is in use. A program goes by the name it gives PipeWire: its application name, else its binary, else the name of its stream. In a row beside another block the large words shrink, and long names are cut short. `relabel` renames the words as it renames titles.

The block watches PipeWire through Quickshell and counts a program's capture while data flows into it:

- from an audio source, which is a microphone or a virtual source standing in for one. A capture of what is playing, taken from an output's monitor as the `spectrum` block and other visualisers do, does not count;
- from a camera: a video source that says it is one, by its V4L2 or libcamera device or its Camera role;
- from any other video source, which is how a screen share through the desktop portal arrives.

A filter that reads the microphone, such as echo cancellation, counts as a program using it while it runs. A program that opens a device itself rather than through PipeWire does not show, and neither does the set's own screen recording, which reads the screen through sway; the microphone it records with `mic` or `both` does.

## The awake block

While `awake` is on, the screens do not go idle: the set's idle lock and screen-off (the `idle` offer) wait, and so does any other idle program that heeds sway's idle inhibitors. The block is lit while it is on. Its reading is the time left, or `ON` without a limit, and its meter is the part of the limit left.

- A click turns it on, with the first of its time limits, or off.
- A right click turns it on with the next limit, and after the last comes round to the first.
- It is one switch for every screen, however many blocks show it.
- It is off whenever the frame starts, so one left on cannot keep a screen on for ever.
- Once the screen is locked it holds nothing off: sway then heeds only the lock screen.

The limits are the `awake.limits` token, in minutes from 0 to 10080 (a week), where 0 is until turned off. These are the defaults:

```json
{ "awake": { "limits": [0, 30, 60, 120] } }
```

The `labels` keys `awake_on` and `awake_off` replace its words `ON` and `OFF`. From a shell or a key binding:

```sh
qs ipc -c lcars call awake toggle        # as a click; also on and off
qs ipc -c lcars call awake next          # as a right click
qs ipc -c lcars call awake minutes 45    # on for 45 minutes; 0 for until turned off
qs ipc -c lcars call awake get           # {"on":true,"limit":45,"left":2699,"limits":[0,30,60,120]}
```

## The todo block

![The todo block in lcars-borg with its card open beside it](../pictures/borg-todo.jpg)

`todo` is a list of things to do. The block shows how many items are open. An item you mark on its card shows above the count, on up to two lines. A click opens the card:

- Type on the `ADD` line and press Enter to add an item at the end. The card has the keyboard while it is open, and Escape closes it.
- Click an item to check it off, which takes it out of the list.
- Hover an item and click `SHOW` at the end of its row to mark it as the one the block shows. Click `SHOWN` to clear the mark. One item at a time can have it. When you check off the marked item, the mark passes to the item at the top of the list, and `UNDO` gives it back.
- `UNDO` appears once something has been checked off, and puts the last item back where it was. It reaches back through the last fifty items checked off since the frame started.
- A list taller than half the screen scrolls.

The list is a plain text file, one item per line, at `~/.config/sway-themectl/todo.txt`. That is beside your overlay, so you can keep it in version control with it. The frame watches the file, so a line appended from a shell shows at once, and it makes the file when you add the first item. The marked item's line starts with `* `. For that reason a star at the start of what you type is dropped. The `todo.file` token names another file; a leading `~` is your home directory:

```json
{ "todo": { "file": "~/notes/todo.txt" } }
```

From a shell or a key binding:

```sh
qs ipc -c lcars call todo toggle          # also open, close
qs ipc -c lcars call todo add "Realign the dish"
qs ipc -c lcars call todo list            # numbered from 1, a star on the marked one
qs ipc -c lcars call todo done 2
qs ipc -c lcars call todo remove "Realign the dish"   # check off by its words, whatever its number
qs ipc -c lcars call todo mark 1          # show item 1 on the block; again to clear
qs ipc -c lcars call todo undo
```

**Questions and reports from agent-todo.** If you keep a list for an agent with agent-todo, what waits for you there can stand on this list until you have dealt with it: a question the agent asks, and a report you are to judge. In agent-todo's config, `<profile>/agent-todo/config`, name the set's script as its hook:

```text
# format: agent-todo's config, one key = value to a line
hook = ~/.config/themes/lcars/lcars/bin/lcars-todo-hook
```

A question then adds an item such as `ANSWER #12 Q1: Which colour should the bar be?`, with the profile's name before the `#` when you have more than one. A report that waits for your verdict adds one too, such as `REVIEW #12: Paint the bar`, and it is checked off when you accept, reject, or drop the item. Once you have answered it with `agent-todo answer 12 ...`, or dropped or accepted its item, the item is checked off, and `UNDO` brings it back like any other. The script only passes this on through `qs ipc -c lcars call todo`, so it needs `qs` on the path of whatever runs agent-todo, and it prints nothing. While the frame does not run, nothing is added and nothing is checked off, and neither is made up for later: an item left over from then is yours to check off. A question that agent-todo itself asks, such as about an item whose blocker you dropped, shows the same way; agent-todo says what settles that one.

## The agents block

`agents` lists the Claude Code sessions that are live on your machine, with what each is doing: `WORKING`, `IDLE`, or what it waits for, such as `PERMISSION` or `INPUT`. Each line takes its state's colour: green while the session works, red while it waits for a permission, amber while it waits for anything else, and none while it is idle. Those are the theme's `ok`, `urgent`, and `warning` roles; a failed session takes `error`. The number beside the block's title is how many sessions there are. A click opens a card with more about each session: the directory it works in, whether it is interactive or a background one, how long it has run, its process id, and what it waits for in Claude Code's own words. It is in no layout by default; add it to one in `modules.json`:

```json
{ "left": ["meters", "net", "agents", "todo", "cascade:procs"] }
```

The list is Claude Code's own. The block asks `claude agents --json`, the command Claude Code documents for status bars, every few seconds while it shows; for that it reads none of Claude Code's files and needs no hooks or settings in Claude Code. A session shows under the name Claude Code gives it, which you can change there with `/rename`.

If you run Claude Code under more than one configuration directory, chosen with `CLAUDE_CONFIG_DIR`, name the others and the block asks each of them as well as the default one. The sessions are then listed directory by directory, each under its directory's name:

```json
{ "agents": { "config_dirs": ["~/.config/claude-other"], "interval": 5, "rows": 6 } }
```

`rows` is how many lines the list may take on the block, headings included; when there are more, the last line says how many sessions are left out, and the card has them all. A directory named in `config_dirs` is given as a full path or one from `~`. It is asked only if it already holds a `.claude.json` and is not your home directory, so a mistyped name cannot make Claude Code set up a new configuration. `bin/lcars-agents` is the helper that does the asking, and prints the merged list as JSON if you want it for something else.

A directory's name is the last part of its path, less a leading dot, and less a leading `claude-` when something is left after it: `~/.claude` reads `claude`, and `~/.config/claude-other` reads `other`. Give a directory a name of your own with `dir_names`, a map from its path to the name, such as `{ "~/.config/claude-other": "work" }`. Where two directories would get the same name, both show their paths instead, judged among the directories the block really asks, so a name does not change as sessions come and go, and not counting one it refuses. An opened entry on the card shows its directory's full path.

**What each session is doing.** Claude Code's list says only that a session is working or waiting. For the rest, let Claude Code run the set's script, `lcars/bin/lcars-agent-hook`, at each step of a session. The card then shows, for each session:

- a line of status: how long it has been working, waiting for you, idle, or compacting; its running subagents; the tool calls its turn has made and how many failed; the background tasks it left running; its permission mode; how long its last turn took; and its model;
- `WANTS`, the exact command or file behind a permission prompt;
- `ASKS`, the question it is waiting for you to answer, or the plan it wants approved;
- `NOW`, the tool it is running;
- `ASKED`, the first line of your last prompt to it;
- `LAST`, the end of the message its last turn ended with: its final line, and in an opened entry its last five lines;
- its subagents, under a line such as `6 SUBAGENTS · 2 FINISHED`.

Each takes one line, cut short where it is longer. Open a session's entry to read them in full, with the kinds of its subagents and background tasks, how long the session has run, and its process id: with the chevron at the end of its line of status or a right click, or with a plain click where the session has no known window. The same again closes it. On the block, a session that is compacting says `COMPACTING`.

**Subagents.** A click on a session's line of subagents unfolds their list in place, and another folds it, whether the session's own entry is open or not. Each subagent has a row: the few words it was started with (else its kind, such as `Explore`), its model in short, the tool it is running, and how long it has run. A finished one is dimmed, and says `done`, or `ended without a word` when it was interrupted or killed and never said it stopped; how long it took stands at its end. A subagent whose tool call waits for your permission is tinted in the `urgent` colour, as a session that waits for one is, and its row shows the call. A click on a row unfolds its details below it: those words in full, its kind, its workflow's phase, its model, its tool calls and how many failed, what it is doing, and, once it is done, the last lines of its last message. What is unfolded stays so as the list refreshes, while the card is pinned, and when you drag it to another screen. The running ones come first, then the finished, each oldest first.

The hook keeps each running subagent's kind, when it began, what it is doing, its tool calls and failures, and when it was last heard from. A subagent that stops moves to the finished ones, with how long it took and the end of the report it gave; the newest 20 are kept, until your next prompt to the session (a turn that a background task's report began keeps them) or until the session starts anew. When a turn ends and Claude Code's list of what still runs in the background holds no subagent and no workflow, any left were stopped without a word, and are marked so. One that has sent no event for 30 minutes is no longer counted as running, nor shown as running.

For the words, the phase, and the model, the hook reads one of Claude Code's own files, the only one it reads: the small `agent-<id>.meta.json` that Claude Code keeps beside each subagent's transcript, in the `subagents` folder of the session's own (`<session transcript less .jsonl>/subagents/`, or below its `workflows/` for a workflow's agents). Claude Code does not document that file, so a later version may move or change it; then those three are left out and everything else still shows. The hook reads it when the subagent starts, and at most twice more while the words are missing; a file that is missing, odd, larger than 16 KiB, or a link gives nothing, and never fails or slows the hook.

Two things need no hook: the git branch checked out in a session's directory stands beside the directory on the card, and the line of a session that waits for you blinks on the block (the `blink` key of the `agents` token turns that off).

**Going to a session's window.** The card marks with a small window each session whose sway window is known. A click on such a session focuses its window and shuts the card, unless the card is pinned; its entry opens with the chevron at the end of its line of status, or with a right click. The window is learned by the hook: when you send a session a prompt, the window that has focus is the one you typed in, whatever the terminal, and under tmux too, so the hook notes it. It does not when the prompt came from elsewhere, which it can tell when the nearest of the session's parent processes that owns a window does not own the focused one. Before your first prompt, or without the hook, the window is found from the session's process: of its parents, the nearest that owns any window counts if it owns exactly one, as a terminal that runs each window in a process of its own does. A window that has closed, or that another program now has, is not used. A session with no known window opens its entry at a click. From a shell, name a session or give its process id; it prints why it could not, or nothing:

```sh
qs ipc -c lcars call agents focus "auth refactor"
```

Hooks are a Claude Code setting, which the set does not touch. Add this to the `hooks` of `~/.claude/settings.json`, and of the `settings.json` in every other configuration directory you use, merging it with any hooks you have:

```json
{
  "hooks": {
    "SessionStart":       [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "UserPromptSubmit":   [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "PreToolUse":         [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "PermissionRequest":  [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "PostToolUse":        [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "PostToolUseFailure": [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "PermissionDenied":   [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "PostToolBatch":      [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "SubagentStart":      [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "SubagentStop":       [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "PreCompact":         [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "PostCompact":        [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "PostModelSwitch":    [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "Stop":               [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "StopFailure":        [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook", "async": true }] }],
    "SessionEnd":         [{ "hooks": [{ "type": "command", "command": "~/.config/themes/lcars/lcars/bin/lcars-agent-hook" }] }]
  }
}
```

Leave any of them out and the card only lacks what that event tells it. The script only watches: it prints nothing and always exits 0, and `async` keeps it from holding a session up. It writes one small file per session under `$XDG_RUNTIME_DIR/lcars-agents/`, readable only by you and gone when you log out; when a session ends, its file is emptied. Know what you are turning on: the first line of your prompts, the last lines of each session's and each subagent's closing message, the words each subagent was started with, the commands and file names your sessions work on, and which window you prompted each from, will be in those files and on the card, on your screen. A session that was already running picks the hooks up by itself and shows its notes from its next step on; if one does not, open `/hooks` in it once, or restart it.

**Notifications.** With the hook in place, a session also sends a notification when it starts to wait for you, because it wants permission, asks a question, or has a plan to approve, and when a long turn of yours ends. A turn that a background task's report began, and a subagent's end, send none. Each names the session by its title, else by its directory, and says only what it waits for or how long the turn took. It never holds the command, the question, or any other words of the session, since a notification can show on a lock screen and stays in the history. It asks for no expiry, so it stays on screen, and in the notification centre, until it is no longer true: the wait's until the session stops waiting, the other until your next prompt to that session, and either until the session ends. A session has one at a time, so a new one takes the old one's place. A click on it focuses the session's window, found as for the card, and nothing is sent while that window has focus. It comes at normal urgency, asking for no sound, so it never raises the red alert. The `notify` and `finished_after` keys of the `agents` token choose which are sent and how long a turn must take ([Tokens](make-it-yours.md#tokens)). `bin/lcars-agent-notify` shows each one and waits for the click.

When the block gets no list it can trust, because its helper's answer cannot be read or Claude Code gave none, it says `NO ANSWER` where it would say `NO SESSIONS`, and stays on screen. The frame's log then has one line with what went wrong, in the helper's own words: `qs log -c lcars`.

## The units block

`units` shows the systemd units that have failed: the system's, as `systemctl --failed` lists them, and your own, as `systemctl --user --failed` does. It stays hidden until one fails. Then it takes the warning colour and shows how many have failed and, under that, their names, a service's without `.service`. Your own units' names start with `~`, which the `units_user` key of the `labels` token changes. When more have failed than four lines hold, the last line counts the rest, as in `+4`. It is in no layout by default; add it to one in `modules.json`:

```json
{ "left": ["meters", "net", "units", "weather", "todo", "cascade:procs"] }
```

It asks every minute, and at once when you click it. It goes on asking while it is hidden for want of a failure, so that it can appear. The `units` token sets `interval`, the seconds between its looks, and `ignore`, shell patterns for units it does not count, matched against the whole name:

```json
{ "units": { "interval": 120, "ignore": ["home-*.mount", "backup@*.service"] } }
```

Without `systemctl` it is hidden, and a manager that `systemctl` cannot reach adds nothing to it. `lcars/bin/lcars-units` does the asking, and prints what it found as JSON if you want it for something else.

```sh
qs ipc -c lcars call units refresh    # ask again now
qs ipc -c lcars call units get        # what the block last heard, as JSON
```

## The timer block

`timer` counts down from a length you choose. The frame has two timers, and every timer block on every screen shows the same ones. Alone in a sidebar the block has room for both and shows them side by side, `TIMER` and `TIMER II`; in a row it shows the first, and `timer:2` in a layout is the second alone:

```json
{ "left": ["timer"], "right": [["timer", "timer:2"]] }
```

Each timer shows the time left as `m:ss`, or `h:mm:ss` from an hour, and a meter of the share of the run that is left:

- A click starts it when it is idle, and pauses or resumes it while it runs. A paused timer says `HOLD`.
- A right click stops it and clears it.
- The length is set in the block. Rest the pointer on a timer and a tab shows at each end: the left one takes a step off, the right one adds one. Each notch of the wheel does the same. A step is ten seconds under a minute, half a minute under five minutes, a minute under half an hour, and five minutes from there, and no length is under ten seconds. On a run the tabs and the wheel move the time left; taking away all it has left stops it.
- The length you set, or started a run with, is kept: a timer goes back to it when it is stopped or cleared, and after a restart of the frame.
- Idle, the timer is a little dimmed and shows the length a click starts.
- At zero it says `DONE` in the theme's warning colour until you click it, and `notify-send`, where it is installed, sends a notification at normal urgency that asks for no sound. Nothing else happens.

On a strip the block is one timer: the first, or the second while that one alone is not idle. Paused, its piece reads `HOLD` and the time left.

The `timer.minutes` token sets the length a timer starts with before you have set one, 25 without it, and the `timer_done` and `timer_paused` labels replace `DONE` and `HOLD`. A run goes on while the frame restarts, as it may at a theme switch, and even with no timer block in the layout: each timer's state is kept in `~/.local/state/lcars/`, in `timer.json` and `timer-2.json`, which are written at each change and at zero, never as it counts.

From a shell or a key binding, with `timer2` in place of `timer` for the second one:

```sh
qs ipc -c lcars call timer start 10      # a 10-minute run; 0.5 is half a minute; 0 for the length it last had
qs ipc -c lcars call timer pause          # also resume and stop
qs ipc -c lcars call timer add -5         # minutes to add, or with a minus to take away
qs ipc -c lcars call timer get            # the phase, the seconds left and in the run, and the clock, as JSON
```

## The stopwatch block

`stopwatch` counts upwards from zero. The frame has one stopwatch, so every stopwatch block on every screen shows the same one. The block shows the time counted as `m:ss`, or `h:mm:ss` from an hour, and a meter that fills once a minute:

- A click starts it when it is idle, and pauses or resumes it after that. A paused stopwatch says `HOLD`.
- A right click clears it to `0:00`.
- Idle, the block is a little dimmed and shows `0:00`. Its label is `CHRONO`, short enough for the time to fit beside it on a strip.
- It counts no further than `99:59:59`, and makes no sound and sends no notification.

It suits half the sidebar's width, beside the timer:

```json
{ "left": [["timer", "stopwatch"]] }
```

The `timer_paused` label replaces `HOLD` here as on the timer. The count goes on while the frame restarts, and even with no stopwatch block in the layout: its state is kept in `~/.local/state/lcars/stopwatch.json`, which is written at each change, never as it counts.

From a shell or a key binding:

```sh
qs ipc -c lcars call stopwatch start      # from zero, whatever it was doing
qs ipc -c lcars call stopwatch pause      # also resume and stop
qs ipc -c lcars call stopwatch get        # the phase, the seconds counted, and the clock, as JSON
```

## The backlight block

`backlight` shows a laptop screen's brightness as a meter and a per cent, and it suits half the sidebar's width. Each notch of the wheel moves it a step, 5 per cent unless the `backlight.step` token says otherwise, and never below a floor that keeps the screen readable, the `backlight.floor` token, 1 per cent by default. A click does nothing. sway binds the brightness keys itself; the block follows them, as it reads the level every two seconds while it shows. It is in no layout by default; add it to one in `modules.json`, and set the tokens in `tokens.json`:

```json
{ "away": ["battery", "backlight", "notify", "meters", "net", "tray?"] }
```

```json
{ "backlight": { "step": 10, "floor": 5 } }
```

The block takes the device under `/sys/class/backlight` that the kernel advises: a `firmware` one, else a `platform` one, else a `raw` one. `lcars/bin/lcars-backlight` reads it and changes it through systemd-logind, which needs no root, or else through `brightnessctl`. Without either, the block shows the level and the wheel does nothing. The frame reads the device once, when it starts. From a shell or a key binding, even with no backlight block in the layout:

```sh
qs ipc -c lcars call backlight up        # a step brighter; also down
qs ipc -c lcars call backlight set 40    # 40 per cent, raised to the floor
qs ipc -c lcars call backlight get       # {"device":"intel_backlight","percent":40,"raw":7757,"max":19393,"step":5,"floor":1,"error":""}
```

## The windows block

`windows` shows an icon for each open window, a taskbar in the sidebar. On sway the windows stand in the order of their workspaces' numbers, those of a workspace together, with a wider gap after them; workspaces named without a number follow, and the scratchpad's windows come last. The icons wrap onto as many lines as they need, and the active window's icon is underlined.

- A window on a workspace whose name has an icon, one or two characters after its number such as a Nerd Font glyph, shows that icon, drawn as the workspaces in the bar draw it.
- Elsewhere a window shows a glyph for its application, from a table of about forty common ones, matched by app id or X11 class. An application the table does not know shows its own icon, in its own colours, and one with no icon a mark with the first letter of its name. The glyphs need a font that has them: see [What it needs](install.md#what-it-needs).
- A click on an icon goes to its window, on sway by sway's own command, so a window on a workspace that is not showing comes forward with its workspace. The block closes nothing.
- The label names the active window's application. While the pointer is over an icon it shows that window's title, cut short to fit.
- It takes no room while no window is open. It is in no layout by default.

`windows:list` shows only the active window, its icon and its title, or, when none of the windows it counts is active, how many are open. A click opens a card that lists every window under its workspace's number and label, each with its icon, its title, and its application's name, the active one marked. A click on a line goes to that window and shuts the card, unless it is pinned.

The `windows` token sets `scope`, `"all"` for every window (the default) or `"screen"` for only those on the block's own screen: on sway the windows of every workspace on that screen, without the scratchpad's, elsewhere only those showing on it. `group`, `true`, gives the windows of one application on one workspace one icon with their count; a click on it then goes to each in turn. `icons` maps an app id to a glyph of your own, which adds to the table or replaces its entry, and an empty string gives that application its own icon. `glyphs`, `false`, turns the table off, so that only workspaces' icons are glyphs. `relabel` renames an application, as it renames titles. Without sway the windows come from the compositor's list of windows for taskbars (wlr-foreign-toplevel-management), in the order they opened, with no workspaces.

```json
{ "windows": { "scope": "screen", "group": true, "icons": { "org.example.Notes": "\uf249", "firefox": "" } } }
```

From a shell or a key binding:

```sh
qs ipc -c lcars call windows list       # every window, numbered from 1: [{"position":1,"appId":"org.wezfurlong.wezterm","title":"notes","active":true,"workspace":"1"}]
qs ipc -c lcars call windows focus 2    # go to window 2; prints why not when there is none
qs ipc -c lcars call windows toggle     # the card of a windows:list block, open or shut
```

`focus` asks for the window, and an empty answer means it was asked. Without sway it asks the compositor, which can leave the request undone in a session with no keyboard or pointer.

## The updates block

`updates` shows how many package updates wait. While some of them fix a security issue, it takes the urgent colour and says how many do, as in `2 SECURITY`. When the last look failed, as it does offline or while a mirror is down, it keeps the last good count and says `STALE`; before any look has succeeded it shows `--`, never a zero it does not know. It is quiet until a look finds something waiting, so `"updates~"` leaves it out. It is in no layout by default; add it to one in `modules.json`:

```json
{ "left": ["meters", "net", "updates~", "weather", "todo", "cascade:procs"] }
```

On Arch it asks `checkupdates`, from pacman-contrib, which syncs a copy of the package database of its own and needs no root; `paru -Qua`, or else `yay -Qua`, for the AUR, where one is installed; and `arch-audit -u`, where it is installed, for the installed packages that have a security issue whose fix is already in the repositories. Those are the security fixes. The block changes nothing and upgrades nothing by itself.

These programs talk to mirrors, so it looks once an hour. `lcars/bin/lcars-updates` does the looking, one look at a time, and keeps the answer in `~/.local/state/lcars/updates.json`, so that a restart of the frame within the hour asks nothing. A failed look is tried again after 5 minutes, and a part of it that failed, such as the AUR's, keeps its last good answer.

A click opens a card: the security fixes first, each with its severity, then the rest, each with its old and new version; when it last looked, and why that failed; CHECK NOW, which looks at once; and UPGRADE, which opens a terminal running the upgrade command, where you type any password. That command is `paru -Syu` where paru is installed, else `yay -Syu`, else `sudo pacman -Syu`. The terminal is the `terminal.float` token's command with the upgrade's words after its own, as `foot` and `kitty` take them; for wezterm, end the token with `start --`, and for a terminal that wants `-e`, with that. The block looks again within half a minute of the upgrade's end, or, after one that ran over two hours, at its next look.

The `updates` token sets `interval`, the minutes between looks (default 60, never under 15); `upgrade`, the upgrade command, run with `sh` in the terminal; and `check`, a command of your own, run with `sh` in place of the Arch programs. It prints a line for each waiting update: its name, then its old and new versions, or only the new one, or neither. It exits 0 even when nothing waits; any other status is a failed look. Without `checkupdates` or `fakeroot`, which it needs, and without `check`, the block is hidden.

```json
{ "updates": { "interval": 120, "check": "~/bin/pending-updates", "upgrade": "sudo apt upgrade" } }
```

That is how it covers other systems; it then counts no security fixes. For `~/bin/pending-updates` on Debian or Ubuntu, from the package lists apt last fetched (fetching them needs root, which a timer of the system's usually has):

```sh
#!/bin/sh
out=$(apt list --upgradable 2>/dev/null) && printf '%s\n' "$out" | sed -n 's|^\([^/]*\)/[^ ]* \([^ ]*\) .*from: \([^]]*\)\]$|\1 \3 \2|p'
```

On Fedora, where `dnf check-update` exits 100 when updates wait and 1 when it fails:

```sh
#!/bin/sh
out=$(dnf -q check-update); [ $? -ne 1 ] && printf '%s\n' "$out" | awk 'NF == 3 { print $1, $2 }'
```

These two were written from the programs' documentation and tried only against stand-ins for `apt` and `dnf`. From a shell or a key binding:

```sh
qs ipc -c lcars call updates get        # what the block last heard, as JSON
qs ipc -c lcars call updates refresh    # look now
qs ipc -c lcars call updates toggle     # the card, open or shut; also open and close
```

## The phone block

`phone` shows a phone paired through [KDE Connect](https://kdeconnect.kde.org/): its name, its battery in per cent with a meter, and a `+` after the per cent while it charges. Not charging, it takes the warning colour below 20% and the urgent colour below 10%. It suits half the sidebar's width, where a long name is cut short. With several phones reachable it shows the one the `phone.device` token names, by its name or its id, else the first. Pair the phone in KDE Connect first; the block pairs nothing. It is in no layout by default; add it to one in `modules.json`, with `~` to keep it out while no phone is reachable:

```json
{ "away": ["battery", "phone~", "notify", "meters", "net", "tray?"] }
```

```json
{ "phone": { "device": "Phone", "interval": 30, "notifications": "list", "rows": 5 } }
```

While notifications wait on the phone, a `•` and their count follow the per cent, as in `76% •3`.

A click opens a card headed by the phone's name. With several phones reachable the heading names each, and so does each phone's part of the card; two phones of one name are told apart by a number, as in `Pixel` and `Pixel 2`. The card has every phone that is reachable: its battery, whether it charges, and, where the phone reports it, the kind and strength of its mobile network. Under each phone are its controls, as far as the phone offers them: RING makes it ring, to find it; PING shows a ping on it; CLIPBOARD sends it this machine's clipboard; LOCK locks it; FILES mounts its storage and opens it in your file manager, as the frame opens a web address (with `xdg-open`). Each acts only when you click it, and says under the phone whether it went, or in a few words why not, as when the storage does not mount. A phone of the usual kind offers no LOCK.

While the phone reports a player, the card shows the title and the artist, the player, and PREVIOUS, PLAY or PAUSE, and NEXT. While notifications wait, it shows how many, and under that the newest, as many as the `phone.rows` token says (default 5): each with its application, its title and text, and DISMISS where the phone lets it be dismissed, then how many more wait. The `phone.notifications` token sets how much of them comes onto the desktop: `"list"` (the default), `"count"` for only the number, so that no text of theirs is read, or `false` for nothing of them. A list taller than half the screen scrolls.

`lcars/bin/lcars-phone` asks `kdeconnect-cli` for the phones every `phone.interval` seconds (default 30), and reads each one's battery and network from KDE Connect's daemon, `kdeconnectd`, with `busctl`. Each look asks the daemon once more for each phone for the count of its notifications, and once for its player; the texts are read only while the card is open, one more call for each one shown. It never starts the daemon: while `kdeconnectd` is not running, the block shows no phone and the card says so. In the `labels` token, `phone_charging` replaces the `+`, `phone_notifications` the `•`, `phone` the name shown when there is none, and `phone_none`, `phone_no_daemon`, and `phone_mobile` the card's words for no phone, no daemon, and a network of unknown kind.

```sh
qs ipc -c lcars call phone get           # what the block last heard, as JSON, with the id of the phone it shows as "shown"
qs ipc -c lcars call phone ring ""       # ring the phone the block shows; or name one: ring "Phone"
qs ipc -c lcars call phone ping Phone    # "" once asked, else why not
qs ipc -c lcars call phone lock Phone    # also mount (which opens the files), play (play or pause), previous, and next
qs ipc -c lcars call phone dismiss Phone 7   # dismiss a notification, by the id that get shows
qs ipc -c lcars call phone toggle        # the card, open or shut; open and close do one of the two
```

## The pipelines block

`pipelines` shows your GitLab CI pipelines: how many are under way, as in `2 RUN`, and how many of your merge requests and projects have a newest pipeline that failed, as in `1 FAILED`, with those pipelines named under that by their project and branch. While one has failed, the block takes the theme's alert colour. It suits half the sidebar's width. It is in no layout by default; add it to one in `modules.json`, with a `~` to keep it out of the way while nothing is under way and nothing has failed:

```json
{ "left": ["meters", "net", "pipelines~", "weather", "todo", "cascade:procs"] }
```

A click opens a card with a line for each pipeline: a mark in its state's colour, the project, the merge request's title or else the branch, GitLab's word for its state, and how long it has run or took. A click on a line opens the pipeline's page in your browser and shuts the card, unless it is pinned. `ASK` asks GitLab again at once, and its arrows turn until the answer is in. The pointer does the same without a click: over the block or over its card it asks again, unless GitLab was asked within the last 15 seconds, and it goes on asking at that pace for as long as it stays. So the card is fresh by the time a click has opened it.

The block asks through `glab`, GitLab's own command-line client, with glab's sign-in: it reads no token, and none of glab's files. Without the `pipelines` token it shows the pipeline of each open merge request you wrote. The token adds projects and sets the rest:

```json
{ "pipelines": { "projects": ["acme/panel", "acme/tools"], "rows": 3, "scope": "all", "host": "gitlab.example.com" } }
```

- `projects`: projects, by their full paths, whose newest pipelines show as well, `rows` of each (default 3).
- `scope`: `mine` (the default) for the pipelines you started in those projects, or `all` for anyone's.
- `host`: a GitLab other than gitlab.com, which glab is signed in to.
- `interval`: the seconds between its looks, at least 30. Without it, the block asks every minute while a pipeline is under way and every five minutes otherwise. It goes on asking while it is out for being quiet.
- `hover`: how many seconds old the last ask must be before the pointer brings on another, 15 by default and at least 5; `0` or `false` leaves the pointer out of it.
- `program`: the client to run, `glab` by default.
- `notify`: `false` sends no notifications.

The card is 820 wide, or half its screen where that is less, and never under 460. Under a pipeline that is under way it says where it stands, as in `stage 3 of 5: test, job unit-tests`; under the newest pipeline of a merge request or project, when it failed, where it failed, as in `failed in stage 2 of 4: build, job compile-arm`. A pipeline with more than 15 stages has its place without the count, and a job is named only when it is sure which one it is. Under a newest pipeline that failed there is one more line, `others: 4 of their last 10 here failed`: how many of the ten newest pipelines that other people started in that project failed, which tells you whether the failure is yours or the project's. These lines come from one more question to GitLab, about six pipelines and three projects at most. Where GitLab does not answer it, the card shows each pipeline's one line as before, and `lcars/bin/lcars-pipelines` says why under `details`.

When a pipeline that the block saw under way ends, one notification says so, with the project and branch, and `passed after 7 min`, `failed after 3 min`, or `canceled after 2 min`. Its default action, a click on it in the set's notification centre, opens the pipeline's page. It asks for no sound. A failure is sent as critical, so that it stays until you dismiss it; where the red alert effect is on, it also raises the red alert, as every critical notification does. A pipeline that had already ended when the block first saw it sends nothing. The pipelines seen under way are noted in `~/.local/state/lcars/pipelines.json`, so one that ends while the frame restarts is still told of. The notifications need `notify-send`.

Signed out of GitLab, the block says `SIGN IN` (see [Troubleshooting](troubleshooting.md#when-something-does-not-show)). Offline, or when GitLab gives no answer, it says `NO ANSWER`, in its calm colour and with no counts; the card keeps the last pipelines it had, says since when, and shows the first line of what glab said, to quote in a report. `relabel` renames its words, as it renames titles. `lcars/bin/lcars-pipelines` does the asking, and prints what it found as JSON if you want it for something else.

```sh
qs ipc -c lcars call pipelines refresh    # ask again now
qs ipc -c lcars call pipelines get        # what the block last heard, as JSON
qs ipc -c lcars call pipelines toggle     # the card, open or shut; also open and close
```

## Your own readout block

A readout runs a command and shows what it prints. As it comes, that is the first line as the value and the next two lines as detail lines; `shape` and `rows`, below, change it. Define it under `readouts` (the example in [Tokens](make-it-yours.md#tokens) defines `load`), then add `readout:load` to a layout.

- `command` is a list of words, or a string that `sh` runs.
- `interval` is in seconds. The default is 60.
- `label` is the title. It defaults to the name in capitals.
- `instance` is an optional word passed to the command, for one script that serves several blocks.
- `shape` and `rows` choose how the block is drawn and how tall it is; see below.
- The block is hidden while no readout of that name exists, so a layout can list one that a machine does not define.

You can list as many readouts as the sidebar has room for.

**Shapes.** A readout is drawn in one of four shapes:

| `shape` | What it shows | Height |
|---|---|---|
| `value`, the default | The first line large, then up to `rows` small lines (default 2). | Grows with `rows`; `"rows": 0` leaves the large line alone. |
| `list` | Up to `rows` small lines (default 4) and no large one. | Grows with `rows`. |
| `line` | The label and the first line side by side, cut short where they do not fit. | One bar. |
| `meter` | A bar, with the first line beside the label as its reading. | The same as a built-in meter. |

`rows` is at most 12. A command that prints fewer lines gets a shorter block.

**Meters.** A `meter` draws its bar from the first number on the first line, so a command may print `63`, `63%`, or `412 GB free`. Print the number plainly, with no thousands separator: `1,234` reads as 1. A line with no number leaves the bar empty and the block its own colour.

- `min` and `max` are the numbers at the bar's two ends. The defaults are 0 and 100.
- `unit` is added to a reading that is a bare number: with `"unit": "%"`, a command that prints `63` shows `63%`.
- `warn` and `crit`, in the command's own numbers, are where the block takes the theme's warning colour and its urgent colour. Leave them out and the block keeps its colour.
- For a gauge where low is bad, such as a battery or free disk space, give `crit` below `warn`. The block then changes colour as the number falls past them.

```json
{
  "readouts": {
    "gpu":  { "label": "GPU", "shape": "meter", "interval": 5, "unit": "%", "warn": 80, "crit": 95,
              "command": "nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits" },
    "cell": { "label": "CELL", "shape": "meter", "warn": 30, "crit": 15,
              "command": "cat /sys/class/power_supply/BAT0/capacity" },
    "up":   { "label": "UP", "shape": "line", "command": "uptime -p | cut -d' ' -f2-" },
    "addr": { "label": "ADDRESSES", "shape": "list", "rows": 4, "command": "ip -br -4 addr | awk '{print $1, $3}'" }
  }
}
```

A meter of your own has no graph: a click on it runs its command, as on any readout.

A click on a readout, or a step of the mouse wheel over it, runs its command again at once, the way i3blocks does. The command finds the button in its environment as `BLOCK_BUTTON`, the name older i3blocks scripts read, and as `button`, the name the current i3blocks uses:

| Button | Value |
|---|---|
| Left | 1 |
| Middle | 2 |
| Right | 3 |
| Wheel up | 4 |
| Wheel down | 5 |

A timed run has neither variable. Every run has the readout's name as `BLOCK_NAME` and `name`, and its `instance` as `BLOCK_INSTANCE` and `instance`. A press while the command is still running is dropped. This volume block turns the wheel into volume steps and a right click into mute:

```json
{
  "readouts": {
    "vol": {
      "label": "VOLUME",
      "interval": 5,
      "command": "case \"$BLOCK_BUTTON\" in 3) wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle ;; 4) wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+ ;; 5) wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%- ;; esac; wpctl get-volume @DEFAULT_AUDIO_SINK@"
    }
  }
}
```

The output differs from i3blocks in one way: here the lines after the first are more text for the `value` and `list` shapes to show, where i3blocks reads the second and third as a short text and a colour.

## A block of your own

A readout shows what a command prints. For anything more, such as a graph or a layout of your own, write the block: a QML file that gets its own data and draws it. The frame gives it its place in the sidebar, its colour, and in `lcars-borg` its ducts.

Put the file in your overlay, in `~/.config/sway-themectl/lcars/quickshell/lcars/Modules/`, and list it in `modules.json` by its name in lower case. A dash starts a new capital: `uptime` is `Uptime.qml`, and `disk-io` is `DiskIo.qml`. A name may hold lower-case letters, digits, and single dashes, and starts with a letter. Run `sway-themectl apply` once after adding the file, which is when the overlay is laid over the theme. After that the frame reloads by itself when the file is written in place. Many editors save by replacing the file, which the frame does not notice: then restart it with `~/.config/themes/active/bin/lcars-restart.sh`.

This one shows how long the machine has been up:

```qml
import QtQuick
import Quickshell.Io
import "../Sidebar"
import ".."

// How long the machine has been up. List it as "uptime", or as "uptime:days" to count in days.
ValueBlock {
    id: root

    property string arg              // what follows the colon in modules.json
    property real seconds: 0

    label: "Uptime"
    value: arg === "days" ? Math.floor(seconds / 86400) + " D" : Math.floor(seconds / 3600) + " H"
    detail: "Since boot"

    FileView {
        id: file

        path: "/proc/uptime"
        onLoaded: root.seconds = parseFloat(text())
    }

    // Read again each minute, and only while the block is on screen.
    Timer {
        interval: 60000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: file.reload()
    }
}
```

```json
{ "left": ["meters", "net", "weather", "uptime", "todo", "cascade:procs"] }
```

What a block can rely on:

- **Its root.** Build on `ValueBlock`, as here, for a large value over one or two small lines, or on `Block` from `../Frame` for anything else. Either gives it the title, the colour, the ducts, and `clicked`, `rightClicked`, `middleClicked`, and `wheel` signals. Give it an `implicitHeight`, which is how the sidebar knows what it needs; `ValueBlock` works its own out.
- **`arg`.** Whatever follows a colon in the list, as in `uptime:days`, reaches a property called `arg`, if the block has one. List a block twice with different arguments for two of it.
- **`line`, `level`, and `lineItem`.** What the block's piece on a top or bottom strip says: see [A block of your own on a strip](#a-block-of-your-own-on-a-strip). Without them it shows its label and value.
- **`available`.** Set it to false while the block has nothing to show, and the sidebar gives its place to the blocks after it.
- **`visible`.** It is false while the block is hidden or dropped for want of room. Poll only while it is true, as the timer here does.
- **`quiet`.** Set it to true while the block has nothing worth showing, and an entry marked `~` leaves it out (see [Blocks that go quiet](#blocks-that-go-quiet)); without the mark it changes nothing. While it is out, `visible` is false and `parent.hushed` is true: a block that learns of something new only by polling should then poll too, as in `running: root.visible || root.parent?.hushed === true`.
- **Its width.** In a row it gets half the sidebar or less. Lay it out from its `width` and elide long text, so that it still reads there.
- **Data.** `Process` runs a command, and `FileView` reads a file, both from `Quickshell.Io`. `SystemStats` has the processor, memory, temperature, fan, and load readings the frame already takes. `GpuStats` has the GPU's, while something holds it with `GpuStats.hold(item, true)`. `Theme.tokens` holds your tokens, for settings of the block's own. Quickshell's services cover sound, the battery, and what is playing.

A block whose file is missing, or does not load, is left out, and the frame's log says so: `qs log -c lcars`. The set's own blocks, in `lcars/quickshell/lcars/Modules/`, are the fuller examples. A file of the same name as one of them replaces it.
