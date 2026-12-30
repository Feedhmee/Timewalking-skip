# Timewalk Skip

World of Warcraft addon that runs a Timewalking raid skip group (Black Temple, Ulduar, Firelands) from one window. Type `/tws` to open it.

1. **List the group.** Pick the raid, enter the name shown (for example `Black Temple skip`) and click. *Copy* selects the name: press Ctrl+C, then Ctrl+V. The addon invites applicants and turns the group into a raid.
2. **Close listing, share quest.** Click when the group is full, or earlier. It removes the listing and shares the raid's quest, so you need the quest yourself.
3. **Queue at Vormu** and press Enter. Your group gets the same question.
4. **Blue mark, thank you, leave.** Click when everyone is in. It marks you with the blue square, sends the raid warning 3 times, 5 seconds apart, then leaves the raid. *Stop* keeps you in.

## Why it isn't one click

World of Warcraft needs a real click to list a group, to remove a listing, to enter a queued raid and to set a raid marker. It lets no addon write a group's name. People who apply alone are invited by themselves. People who apply as a group need one click per group, so an **Invite the rest** button appears for them.

## Install

With WowUp: **Get Addons > Install from URL**, with this repository's address. By hand: put the `TimewalkSkip` folder in `World of Warcraft\_retail_\Interface\AddOns`.
