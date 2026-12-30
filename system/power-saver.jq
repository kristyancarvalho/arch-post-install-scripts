def merged($extra): reduce $extra[] as $command (.; if index($command) then . else . + [$command] end);
# Drop the commands saved under the earlier Hyprism name before adding the current ones.
def current: map(select(contains("/hyprism/theme/") | not));

(if $nvidia == "" then [] else ["echo auto > \($nvidia)/power/control"] end) as $gpu_on
| (if $nvidia == "" then [] else ["echo on > \($nvidia)/power/control"] end) as $gpu_off
| .powerSaver = ({autoOnBattery: true, reduceEffects: true} + (.powerSaver // {}))
| .powerSaver.onEnable = ((.powerSaver.onEnable // []) | current | merged($gpu_on + [
    "hyprctl eval 'hl.config({ decoration = { rounding = 0, inactive_opacity = 1.0 }, render = { direct_scanout = 1 } })'",
    "for s in \"$XDG_RUNTIME_DIR\"/kitty-*; do [ -S \"$s\" ] && kitten @ --to \"unix:$s\" set-background-opacity --all 1; done; true"
  ]))
| .powerSaver.onDisable = ((.powerSaver.onDisable // []) | current | merged($gpu_off + [
    "o=$(awk '{print $2}' \"${XDG_CACHE_HOME:-$HOME/.cache}/atomsk/theme/kitty-opacity.conf\"); for s in \"$XDG_RUNTIME_DIR\"/kitty-*; do [ -S \"$s\" ] && kitten @ --to \"unix:$s\" set-background-opacity --all \"$o\"; done; true"
  ]))
