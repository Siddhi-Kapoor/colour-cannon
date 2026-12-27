# Colour Cannon - Holi Street
A 60-second arcade game: mix gulal colours, splash moving mural panels and bring a grey street to life.
Made with Godot 4 (Compatibility renderer). All art and sound are generated in code.

## Controls
1/2/3: red/yellow/blue (two to mix) | Left-click: shoot | 0, Space or right-click: clear | P/Esc: pause

## Run
Import `project.godot` in Godot 4.x and press F5.

## 30-second pitch
"Holi is about colour changing a whole street, so we made colour the mechanic.
You don't just shoot targets: you mix each shade under time pressure, then lead your shot.
Every hit permanently repaints the neighbourhood, so your score is something you can see.
It's a one-minute, play-again arcade game, with every visual and sound built in code."

## Testing checklist
- [ ] Menu, How to Play, Back and sound toggle work
- [ ] 1+2 orange, 1+3 purple, 2+3 green; clear works
- [ ] Right colour scores and paints a building; wrong colour and misses cost a life
- [ ] Fifth hit in a row shows the rainbow and adds 500
- [ ] Pause and resume freeze and continue the game
- [ ] Round ends at 0 seconds and at 0 lives; Replay resets everything
- [ ] High score survives closing and reopening
- [ ] Web build: clicks line up after resizing and in fullscreen; sound plays
