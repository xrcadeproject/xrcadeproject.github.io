# XRCade website

- `index.html`, `style.css`, `img/`, `fonts/`. No build step, no framework, no external requests. A push to `main` goes live.
- Keep the text short: the whole page reads in well under a minute. No fact, link or button twice.
- Never name a real arcade game, its maker or a loader. Say "WACVR", "MaiDXR" or "your game".
- The cabinets are dark until the visitor starts the game. Every picture needs a `-lit` twin from the same camera.
- Never edit, tint or redraw the pictures of WACVR, and do not feed them to generative AI. Cropping is fine.
- Commits: Conventional Commits, `type(scope): subject`.

## After a release of XRCade

For every release, not for previews. The release has to be public, with its cabinets.

1. `img/rendered-from.txt` has the commits the pictures show. Go through everything since then, in XRCade and in both cabinets: `CHANGELOG.md`, then `git log --stat <old commit>..v<version>`.
2. Something visible changed (a cabinet, its lights, the arcade room, the sign, the renderer), or you are not sure: render all pictures again.

   ```powershell
   ./tools/render.ps1 -Godot <Godot .NET, console> -Version <version>
   ```

3. Look at every new picture beside the old one. The sign is free and centred, no cabinet is cut off, dark means dark, and each `-lit` twin has the same camera. A cabinet that grew or moved needs new numbers in `tools/render.gd`, and in `style.css` for the names below it.
4. Nothing visible changed: keep the old pictures, `git restore img`.
5. Compare the page with the release: the sentence at the top, the cabinets that come along, the links. Change only what is wrong now. A new feature is no reason for more text.
6. `npm install`, `npm run check`, look at `.shots/`. Commit, push, and look at https://xrcadeproject.github.io.
7. Tell the owner what changed, or that nothing had to.
