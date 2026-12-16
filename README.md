# Hidden Item Sparkles

A small mod for [Gen1Recomp](https://github.com/bryanthaboi/gen1recomp) that marks every
hidden item you have not picked up yet with a blinking sparkle on the overworld.

<p align="center">
  <img src=".github/assets/demo.gif" width="406" alt="A blinking sparkle marking a hidden item on a tree tile in Pokémon Yellow">
</p>

*Versión en español más abajo.*

## What it does

- Every **hidden item** still waiting on the map gets a small blinking sparkle on its tile.
  Once you pick it up, the sparkle is gone.
- **Hidden Game Corner coins** are marked too (can be switched off).
- Items on a **connected map** you can already see across a route edge are marked as well.
- In the classic color modes (OG YELLOW, SGB, …) the sparkle is black and white, so the game
  colors it with the map palette like any other sprite. In **ADVANCED** it is gold.
- It is **purely visual**: it reads the game's own hidden-item list and your save's
  "already collected" list, and changes nothing in the game or the save.

Supports Pokémon **Red, Blue and Yellow** (Gen 1).

## Controls and options

| | |
|---|---|
| **H** | Hide or show the sparkles while walking around (until the game restarts) |
| **SHOW HIDDEN ITEMS** | Turn the mod's markers on or off (mod manager, F10) |
| **HIDDEN COINS TOO** | Also mark hidden Game Corner coins |

## Limitations

The sparkles are drawn in the normal **2D view** only. With the engine's TILT view or a 3D
world mod (such as Dramaless Shape) active, they are not shown.

## Install

1. Download `hidden_item_sparkles-<version>.zip` from
   [Releases](https://github.com/depende3000/hidden_item_sparkles/releases), or install it
   from the launcher's MODS tab.
2. Extract it into Gen1Recomp's `mods/` folder as `mods/hidden_item_sparkles/`.
3. Enable **Hidden Item Sparkles** in the MODS tab.

Because `manifest.json` declares this repository, the launcher can offer updates when a new
release is published.

## Permissions

`engine_internals`: the mod wraps the overworld's world draw to add the markers, and the
game's key handler for the **H** toggle. It does not use the network or the file system.

---

## Español

Un mod pequeño para [Gen1Recomp](https://github.com/bryanthaboi/gen1recomp) que marca con un
destello parpadeante cada **objeto oculto** que aún no has recogido.

- Cada objeto oculto pendiente muestra un destello en su casilla; al recogerlo, desaparece.
- También marca las **fichas ocultas** del Casino (se puede desactivar).
- En los modos de color clásicos el destello es blanco y negro y el juego lo colorea con la
  paleta del mapa; en **ADVANCED** es dorado.
- Es **solo visual**: no cambia nada del juego ni de la partida guardada.

**Controles:** **H** oculta o muestra los destellos mientras caminas. En el gestor de mods
(F10): **SHOW HIDDEN ITEMS** y **HIDDEN COINS TOO**.

**Limitación:** solo se dibuja en la **vista 2D** normal, no con TILT ni con mods 3D.

**Instalación:** descarga el `.zip` de
[Releases](https://github.com/depende3000/hidden_item_sparkles/releases), extráelo en
`mods/hidden_item_sparkles/` y actívalo en la pestaña MODS.

## License

[MIT](LICENSE)
