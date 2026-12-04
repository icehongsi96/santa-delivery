# Credits

The arcade reuses the assets of the Santa delivery game in the parent folder.
Most are CC0 (public domain); the Santa models and one music track require the attribution below.

- 3D models: **Holiday Kit 2.0** by Kenney (www.kenney.nl), CC0 — `assets/models/`
- Santa (rigged, animated): **Santa Claus** by J-Toastie, Creative Commons Attribution (CC-BY),
  via Poly Pizza (https://poly.pizza/m/WQP3xjYjPy) — `assets/models/santa-claus.glb`
- Santa and gift sack: **Santa** by MiniPoly, Creative Commons Attribution (CC-BY),
  via Poly Pizza (https://poly.pizza/m/DYuGfRWcOM) — `assets/models/santa.glb`
- Sleigh: AI-generated for this project with Tripo (text-to-3D, via Higgsfield) —
  `assets/models/sleigh-ai.glb`
- Snow surface (normal and roughness maps): **Snow Floor** from Poly Haven (https://polyhaven.com/a/snow_floor),
  CC0 — `assets/textures/`
- Music: **It's Snowtime** by Fablefly Music, free for personal and commercial use
  with credit to Fablefly Music (https://fablefly-music.itch.io/its-snowtime) — `assets/audio/music_game.mp3`
- Music: **Cheerful Christmas Time** by Tarush Singhal (blitzdose), CC0,
  via OpenGameArt — `assets/audio/music_cheerful.mp3`
- Music: **Jingle Bells** by gerardogc2378, CC0, via OpenGameArt — `assets/audio/music_title.mp3`
- Music: `assets/audio/bgm_*.wav` are original arrangements of public-domain carols, synthesized for this
  project by `tools/make_music.gd` from the scores in `tools/music_scores.gd`. No recordings by others are used in them.
  The tunes: God Rest Ye Merry, Gentlemen (English traditional), Deck the Halls (Welsh traditional),
  Jingle Bells (J. Pierpont, 1857), Angels We Have Heard on High (French traditional),
  Jolly Old Saint Nicholas (American, 19th century), We Wish You a Merry Christmas (English traditional),
  Ding Dong Merrily on High (16th-century French dance tune), Silent Night (F. Gruber, 1818),
  O Christmas Tree (German traditional), Good King Wenceslas (13th-century tune "Tempus adest floridum"),
  Carol of the Bells (M. Leontovych, "Shchedryk", 1916).
- Sound effects: the short `assets/audio/*.wav` effects (deliver, drop, miss, jingle, start, tick, timeup)
  were generated for the Santa delivery game; the rest are synthesized at startup by `main.gd`
  and, for game 12, by `games/g12_workshop/sfx.gd`.
- Sky, mountains, gift boxes and all game code: made for this project.
- Game 11 (Santa's Present Delivery) is the Santa delivery game from the parent folder, adapted to run
  inside the arcade. Game 12 (Santa's Gift Workshop) is a Christmas block puzzle made as a separate
  project (`C:\테트리스`); it draws everything in code and uses no outside assets.
