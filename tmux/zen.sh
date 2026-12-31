#!/usr/bin/env bash
# Centre a single-pane window on a wide monitor by flanking it with blank panes.
# tmux can shrink a window (window-size manual) but always draws it flush left,
# so padding panes are the only way to actually centre the text.
set -euo pipefail

# `reap` runs from the pane-exited hook, which fires after the pane is gone. A
# window holding nothing but pads can never close on its own — cat blocks forever
# — so it sits there named "cat" and stalls the session teardown. Drop it.
if [ "${1:-}" = reap ]; then
	for w in $(tmux list-windows -a -F '#{window_id}'); do
		flags=$(tmux list-panes -t "$w" -F '#{@zen_pad}' 2>/dev/null) || continue
		if [ -n "$flags" ] && ! printf '%s\n' "$flags" | grep -qv '^1$'; then
			tmux kill-window -t "$w"
		fi
	done
	exit 0
fi

list_pads() {
	tmux list-panes -t "$1" -F '#{pane_id} #{@zen_pad}' 2>/dev/null | awk '$2 == "1" { print $1 }'
}

target=$(tmux show -gqv @zen_width)

# the two pane borders eat a column each, so back them out of the split size
pad_width() {
	echo $(( ($1 - ${target:-120} - 2) / 2 ))
}

# `fit <window>` runs from the window-resized hook: tmux spreads a resize across
# every pane, so put the pads back to size. Skip zoomed windows, since
# resize-pane would unzoom them.
if [ "${1:-}" = fit ]; then
	pads=$(list_pads "$2") || exit 0
	[ -n "$pads" ] || exit 0
	read -r zoomed width <<<"$(tmux display -p -t "$2" '#{window_zoomed_flag} #{window_width}')"
	[ "$zoomed" = 0 ] || exit 0
	pad=$(pad_width "$width")
	[ "$pad" -ge 1 ] || pad=1
	for id in $pads; do tmux resize-pane -t "$id" -x "$pad"; done
	exit 0
fi

# `bounce <window>` runs when a pad becomes the active pane: go back to the real
# pane, preferring the one just left in case the middle has been split.
if [ "${1:-}" = bounce ]; then
	back=$(tmux list-panes -t "$2" -F '#{?@zen_pad,pad,#{pane_last}} #{pane_id}' 2>/dev/null \
		| grep -v '^pad' | sort -r | awk 'NR == 1 { print $2 }') || exit 0
	[ -z "$back" ] || tmux select-pane -t "$back"
	exit 0
fi

win=$(tmux display -p '#{window_id}')

pads=$(list_pads "$win")
if [ -n "$pads" ]; then
	for pad in $pads; do tmux kill-pane -t "$pad"; done
	tmux setw -t "$win" -u pane-border-style
	tmux setw -t "$win" -u pane-active-border-style
	exit 0
fi

read -r panes width <<<"$(tmux display -p '#{window_panes} #{window_width}')"

if [ "$panes" -ne 1 ]; then
	tmux display-message "zen: needs a single pane"
	exit 0
fi

pad=$(pad_width "$width")
if [ "$pad" -lt 5 ]; then
	tmux display-message "zen: window is already narrow enough"
	exit 0
fi

# cat blocks forever without printing; a sleep would expire and drop the pane.
for side in -hb -h; do
	id=$(tmux split-window -dP -F '#{pane_id}' -t "$win" "$side" -l "$pad" cat)
	tmux set -p -t "$id" @zen_pad 1
	tmux select-pane -d -t "$id"   # ignore typing if focus lands here
done

border=$(tmux show -gv @zen_border || true)
tmux setw -t "$win" pane-border-style "fg=${border:-default}"
tmux setw -t "$win" pane-active-border-style "fg=${border:-default}"
