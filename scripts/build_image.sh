#!/usr/bin/env bash
# Build one of our images reproducibly: the same commit gives the same digest, on any machine (docs/reproduce.md).
#
#   scripts/build_image.sh ingestion          build, print the digest, compare it with the registry's
#   scripts/build_image.sh transform --push   build and push to the registry
set -euo pipefail

REG=europe-west1-docker.pkg.dev/data-engineering-i2/dataeng

case "${1:-}" in
  ingestion) IMAGE=toes-ingestion ;;
  transform) IMAGE=toes-dbt ;;
  *) echo "usage: $0 ingestion|transform [--push]" >&2; exit 2 ;;
esac
DIR=$1
PUSH=false
[ "${2:-}" = "--push" ] && PUSH=true

cd "$(git rev-parse --show-toplevel)"

# What goes into the image: the folder, without its README (a doc change must not change the image).
INPUTS=("$DIR" ":(exclude)$DIR/README.md")
if [ -n "$(git status --porcelain -- "${INPUTS[@]}")" ]; then
  echo "$DIR has uncommitted changes: commit them first, the tag must name what is in the image." >&2
  exit 1
fi

# Tag and date both come from the last commit that changed the image's inputs.
TAG=$(git log -1 --format=%h -- "${INPUTS[@]}")
export SOURCE_DATE_EPOCH=$(git log -1 --format=%ct -- "${INPUTS[@]}")
REF=$REG/$IMAGE:$TAG
META=$(mktemp)

# --provenance=false: the attestation holds the build time.
# rewrite-timestamp=true: every file in the layers dated SOURCE_DATE_EPOCH, not the build time.
docker buildx build \
  --platform linux/amd64 \
  --provenance=false \
  --output "type=image,name=$REF,push=$PUSH,rewrite-timestamp=true,unpack=false" \
  --metadata-file "$META" \
  "$DIR"

BUILT=$(python3 -c "import json, sys; print(json.load(open(sys.argv[1]))['containerimage.digest'])" "$META")
rm -f "$META"
echo "built      $REF"
echo "digest     $BUILT"

if $PUSH; then
  echo "pushed     $REG/$IMAGE@$BUILT"
else
  PUSHED=$(docker buildx imagetools inspect "$REF" --format '{{json .Manifest}}' 2>/dev/null \
    | python3 -c "import json, sys; print(json.load(sys.stdin)['digest'])" 2>/dev/null || true)
  if [ -z "$PUSHED" ]; then
    echo "registry   no image tagged $TAG yet"
  elif [ "$PUSHED" = "$BUILT" ]; then
    echo "registry   $PUSHED  MATCH"
  else
    echo "registry   $PUSHED  DIFFERENT" >&2
    exit 1
  fi
fi
