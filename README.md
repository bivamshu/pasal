# PASAL (पसल)

A small Nepali shop you run by hand. Buy supplies at the market, cook every order yourself, look after your regulars, and make the rent. Built with Godot 4 and typed GDScript, and it runs in the browser.

![The shop during Holi](docs/shop.png)

| Cooking is close up | Decorated for Tihar |
| --- | --- |
| ![Tossing noodles in a wok](docs/wok.png) | ![The shop at Tihar](docs/tihar.png) |

## What's in it

- **Hands-on cooking.** Fold momo, steam them, chop vegetables, toss chow mein, pour tea. Heat, timing and how evenly you cut all change the plate.
- **A 21-day story**, with rent, a family loan, regulars who buy on credit, a helper and an ending.
- **Your own kind of place.** Turn the shop into a chiya pasal, café, bhatti or bar, with new rooms, furniture, paint, a pool table and TV football.
- **Festivals.** Dashain, Tihar, Holi, Losar, Jatra and New Year change the street and the shop.

## Run it

Open `project.godot` in Godot 4.8 and press Play.

To play in a browser, export the Web preset to `build/web/index.html`, then run `play.bat` (needs Python).

## How it's built

| Folder | What |
| --- | --- |
| `sim/` | The rules: money, stock, customers, cooking. |
| `view/` | Everything you see and hear. |
| `tests/` | Rule checks, and robot shopkeepers that play whole games. |
| `tools/` | The web build and the sound generator. |

`tests/run_all.sh` runs the rule checks and the robots, eight at a time. The robots play well, greedily or sloppily, which is how the game's economy is balanced. Set the Godot path at the top of the script first.

The font is [Baloo 2](assets/fonts/Baloo2-OFL.txt), under the SIL Open Font License.
