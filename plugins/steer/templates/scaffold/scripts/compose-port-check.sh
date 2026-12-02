#!/usr/bin/env sh
# steer - fail `docker:up` early when another Compose project already publishes one of this stack's host ports.
# Two worktrees can draw the same offset from scripts/worktree-env.sh, and compose alone says only "port is already allocated".
# Fails open: with no docker, no daemon or an invalid compose file, compose reports its own error.
set -u

config=$(docker compose config 2>/dev/null) || exit 0
project=$(printf '%s\n' "$config" | sed -n 's/^name: *//p' | head -n 1)
ports=$(printf '%s\n' "$config" | awk '
	/^ *- / { port = "" }
	/^ *(- )?published:/ { port = $0; sub(/.*published:/, "", port); gsub(/[^0-9]/, "", port) }
	/^ *(- )?protocol:/ { if (port != "") print port "/" $NF; port = "" }
' | sort -u)

clash=$(for p in $ports; do
	docker ps --filter "publish=$p" \
		--format '{{.Label "com.docker.compose.project"}}|{{.Label "com.docker.compose.project.working_dir"}}|{{.Names}}' 2>/dev/null |
		while IFS='|' read -r owner dir name; do
			[ -n "$name" ] || continue
			[ "$owner" = "$project" ] && continue
			if [ -n "$owner" ]; then
				printf '  %s: Compose project %s (%s)\n' "${p%/tcp}" "$owner" "$dir"
			else
				printf '  %s: container %s\n' "${p%/tcp}" "$name"
			fi
		done
done)
[ -n "$clash" ] || exit 0

gitdir=$(git rev-parse --absolute-git-dir 2>/dev/null) || gitdir='<git dir>'
cat >&2 <<EOF
Host ports this stack ($project) needs are already published:
$clash
The likely cause: each linked worktree takes a port offset from scripts/worktree-env.sh, and two drew the same one.
Pin this worktree to another offset (a multiple of 10, from 10 to 890), then re-run:
  echo <offset> > "$gitdir/steer-worktree-offset"
For one run only, set STEER_WORKTREE_OFFSET=<offset> in the command's environment.
EOF
exit 1
