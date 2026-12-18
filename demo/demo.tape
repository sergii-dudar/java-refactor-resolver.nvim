Output demo.gif

Set Shell "bash"
Set FontFamily "CaskaydiaCove Nerd Font"
Set FontSize 36
Set Width 2560
Set Height 1440
Set Padding 0
Set TypingSpeed 40ms
Set Framerate 30

# Hidden: start the editor, wait for jdtls, then show the whole project in the file tree with the
# cursor on the open file.
Hide
Type "cd $DEMO_PROJECT && clear && nvim -i NONE src/main/java/com/acme/order/OrderService.java" Enter
Sleep 30s
Space
Type "E"
Sleep 2s
Type@5ms ":lua local s = require('neo-tree.sources.manager').get_state('filesystem'); s.commands.expand_all_nodes(s)" Enter
Sleep 2s
Type "R"
Sleep 2s
Type "5j"
Sleep 1s
Show

# 1. move a class to another package: cut it, then paste it into the package
Sleep 1500ms
Type "j"
Sleep 600ms
Type "x"
Sleep 1200ms
Type "j"
Sleep 600ms
Type "p"
Sleep 4s

# 2. rename the class
Type "2j"
Sleep 600ms
Type "b"
Sleep 900ms
Ctrl+U
Sleep 400ms
Type@80ms "PriceEngine"
Sleep 600ms
Enter
Sleep 4s

# 3. rename the package, then open the two new folders
Type "5k"
Sleep 600ms
Type "r"
Sleep 900ms
Ctrl+U
Sleep 400ms
Type@80ms "sales"
Sleep 600ms
Enter
Sleep 1800ms
Type "3j"
Sleep 500ms
Enter
Sleep 900ms
Type "7j"
Sleep 500ms
Enter
Sleep 3s

Hide
Type ":qa!" Enter
Sleep 500ms
