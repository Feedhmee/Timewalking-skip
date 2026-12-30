# Timewalk Skip

World of Warcraft addon that runs a Timewalking raid skip group (Black Temple, Ulduar, Firelands) from one window. Type `/tws` to open it.

1. **List the group.** Pick the raid, enter the name shown (for example `TW Black Temple skip`) and click. *Copy* selects the name: press Ctrl+C, then Ctrl+V. The addon accepts applicants and turns the group into a raid.
2. **Close listing, share quest.** Click when the group is full, or earlier. It removes the listing and shares the raid's quest, so you need the quest yourself.
3. **Queue at Vormu** and press Enter. Your group gets the same question.
4. **Blue mark, thank you.** Click when everyone is in. It marks you with the blue square and sends the raid warning 3 times, 10 seconds apart unless you set another number. *Stop* ends it early.
5. **Leave group.** Leaves when you want to.

Two buttons write in the group's chat: *Share quest text* welcomes people and says when the quest comes, and *Goodbye* thanks them before you leave.

The window also counts the gold players trade you during a skip run, until you click *Reset tips*. Gold sent by mail isn't counted.

## Why it isn't one click

World of Warcraft needs a real click to list a group, to remove a listing, to enter a queued raid and to set a raid marker. It lets no addon write a group's name. If the game also refuses automatic invites, an **Accept applicants** button appears.

## Install

With WowUp: **Get Addons > Install from URL**, with this repository's address. By hand: put the `TimewalkSkip` folder in `World of Warcraft\_retail_\Interface\AddOns`.
