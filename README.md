# Marlo's Tackle

A new villager for your island: Marlo, a lazy bear who runs a fishing shop out of his house.
A Luau mod for [Project Horizons](https://github.com/ProjectHorizons/Horizons), the PC version of Animal Crossing: New Horizons 3.0.3.

## [⬇ Download Marlo's Tackle 1.1.0](https://github.com/issac2143/Marlos-Tackle/releases/download/v1.1.0/Marlos-Tackle-1.1.0.zip)

Take **Marlos-Tackle-1.1.0.zip** from Releases, not "Source code" or the green Code button: those hold only the scripts, without the mod's `romfs` files.

> **Before you play:** back up your save (the game's `user` folder). Game version 3.0.3 only. English texts. Not tested online.

![Marlo's Tackle](screenshots/1_thumbnail.jpg)

## What you get

- **A walk-in shop.** Marlo stands behind his counter until 10 PM, then goes out. No phone app: go see him, or find him on the island.
- **A real tackle shop inside.** Log walls, shelves of gear, a fish tank, and a tape deck playing music. The menus have their own splashy sounds.
- **Fish for bells.** He pays twice what Nook's pays. His stock has fishing gear, rods, nets and fishy furniture that changes every day.
- **A fishing barrel.** Pick what you like, or press Y and pick how many, then pay for all of it at once, from your bank savings first.
- **Six new rods.** Five of them help you fish: more time to react, faster reeling or better fish. They never break.
  Each has its own look, in your hands and in your pockets.
- **Five special baits.** For bigger fish, night fish, or fish the museum doesn't have yet. They are items you throw like fish bait,
  and each leaves crumbs of its own color in the water.
- **Two quests.** A fish of the day for bells or a DIY recipe, and five rare fish for his best rod.
- **Customer ranks.** Bring him 3, 10 and 25 fish to become a Regular, a Good bud and his Best bud. Each rank sends a letter with
  special bait, and his Best bud gets a photo you can't get anywhere else.
- **A warm welcome.** The morning he opens, Marlo sends you a letter with a few baits. On your first visit he shows you around, and later he
  drops a fishing tip now and then.

| | |
| --- | --- |
| ![Visit the shop](screenshots/2_shop.jpg) | ![Meet Marlo](screenshots/3_talk.jpg) |
| ![6 new rods](screenshots/4_rods.jpg) | ![Moonlight rod](screenshots/5_moonlight.jpg) |
| ![Fish of the day](screenshots/6_quest.jpg) | |

## Install

1. Close the game and **make a copy of its `user` folder**. That is your island.
2. Download [`Marlos-Tackle-1.1.0.zip`](https://github.com/issac2143/Marlos-Tackle/releases/download/v1.1.0/Marlos-Tackle-1.1.0.zip) (not "Source code") and unzip it. You get a `marlo` folder with `romfs` in it.
3. Drag the `marlo` folder into the game's `mods` folder (next to `config.ini`), or import the zip in the launcher's **Mods**.
4. In the launcher, open **Mods** and turn **Marlo's Tackle** on.

Marlo asks for a spot once Resident Services is a building and you have fewer than ten villagers. He gives you a kit, you set it down,
and he opens the next morning.

## Settings

Press F1 in the game and open **Mods**: prices, what he pays, rod perks, opening hours, whether he may move in, and more.

## Good to know

- **Leave the mod on once Marlo lives on your island.** If the island loads without it, his rods, baits, furniture, photo and poster disappear from
  your pockets, and his house is emptied. Turn the mod back on and he gets his house back, but not the things you lost.
  If another villager has moved into his plot by then, he asks for a new one.
- It adds items 6401 to 6406 and 14987 to 14999, and villager `bea16`. It can't be used with another mod that adds items or a villager with the same numbers.
- All texts are in English.
- Not tested online or with visitors.

## What is in this repository

- `scripts/`: all of the mod's Luau scripts, as they go into the mod (`main.luau` is the shop, `look.luau` the drawing, `ranks.luau` the
  customer ranks, `letter.luau` his letters, `quests.luau` the quests, `bait.luau` and `rods.luau` the baits and rods, `counter.luau`,
  `hours.luau`, `movein.luau` and `stay.luau` his house, place and hours).
- The finished mod, with its pictures, models and tables, is the download on [Releases](https://github.com/issac2143/Marlos-Tackle/releases).

## Credits

- Loathe: idea, design choices and testing.
- Nintendo: the original game, its characters, and the game parts the mod builds on.
- Claude (Anthropic), https://claude.ai: wrote the code and made the art (see below).
- Project Horizons and its mod kit.

## AI disclosure

The ideas, the design choices and the testing are the author's. Claude (Anthropic) wrote the code and made the art.

## License

Downloading and playing: yes. Reuploading, changing or reusing parts: please ask first. Selling: no.

This is a fan-made mod. It is not made or approved by Nintendo. Animal Crossing is a trademark of Nintendo.
