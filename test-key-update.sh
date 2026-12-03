#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source ./install.sh

fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
export TMPDIR="$fixture/tmp"
mkdir "$TMPDIR"
thing=arn:aws:iot:ap-southeast-2:123456789012:thing/pi-test
new_key=$(node -e 'process.stdout.write(require("node:crypto").generateKeyPairSync("ml-dsa-44").privateKey.export({type:"pkcs8",format:"der"}).toString("base64"))')
jq -n --arg thing "$thing" '{
  targetArn:$thing, deploymentId:"old", isLatestForTarget:true, revisionId:"2",
  components:{"com.spokehub.OnsiteAgent":{componentVersion:"0.4.0", configurationUpdate:{
    merge:({HubBaseUrl:"https://hub.example/api",OnsiteAgentClientId:"abc",OnsiteAgentPrivateKey:"old-key",
      OnsiteAgentTransport:"fbi",extra:17}|tojson)}},other:{componentVersion:"1.0.0"}},
  tags:{test:"one"}, deploymentPolicies:{failureHandlingPolicy:"ROLLBACK"}
}' >"$fixture/base"

_existing() { [[ $1 == THING_NAME ]] && printf 'pi-test'; }
ask_secret() { printf -v "$1" '%s' "$new_key"; }
confirm() { [[ ${cancel:-no} == no ]]; }
system_node() { node "$@"; }
aws() {
  case "$1 $2" in
    'sts get-caller-identity') echo '{}' ;;
    'iot describe-thing') echo "$thing" ;;
    'greengrassv2 list-deployments')
      local latest=old
      if [[ -e "$fixture/listed" && ${changed:-no} == yes ]]; then latest=concurrent; fi
      touch "$fixture/listed"
      jq -n --arg t "$thing" --arg id "$latest" '{deployments:[{targetArn:$t,deploymentId:$id}]}' ;;
    'greengrassv2 get-deployment') cat "$fixture/current" ;;
    'greengrassv2 create-deployment')
      [[ -z ${ONSITE_AGENT_PRIVATE_KEY+x} && $3 == --cli-input-json && $4 == file://* ]]
      cp "${4#file://}" "$fixture/created"
      echo new ;;
    'greengrassv2 list-effective-deployments')
      jq -n --arg status "${status:-SUCCEEDED}" '{effectiveDeployments:[
        {deploymentId:"old",coreDeviceExecutionStatus:$status},{deploymentId:"new",coreDeviceExecutionStatus:"SUCCEEDED"}]}' ;;
    *) echo 'Unexpected AWS call' >&2; exit 1 ;;
  esac
}
for existing_secret in '' stable; do
  jq --arg secret "$existing_secret" '.components["com.spokehub.OnsiteAgent"].configurationUpdate.merge |=
    (fromjson | .OnsiteAgentCheckpointSecret=$secret | tojson)' "$fixture/base" >"$fixture/current"
  update_client_key >"$fixture/output" 2>&1
  EXPECTED_KEY="$new_key" jq -e --arg secret "${existing_secret:-old-key}" --slurpfile current "$fixture/current" '
    . as $next | $current[0] as $old |
    $next == ($old | del(.deploymentId,.isLatestForTarget,.revisionId)
      | .components["com.spokehub.OnsiteAgent"].configurationUpdate.merge |=
        (fromjson | .OnsiteAgentPrivateKey=env.EXPECTED_KEY | .OnsiteAgentCheckpointSecret=$secret | tojson))' "$fixture/created" >/dev/null
  if grep -qF -f <(printf '%s\n' "$new_key" old-key stable) "$fixture/output"; then exit 1; fi
  rm "$fixture/created" "$fixture/listed"
done
cp "$fixture/base" "$fixture/current"
cancel=yes update_client_key >/dev/null
[[ ! -f "$fixture/created" ]]
for failure in changed pending missing-secret old-version bad-key; do
  rm -f "$fixture/listed"
  cp "$fixture/base" "$fixture/current"
  if (
    case $failure in
      changed) changed=yes ;;
      pending) status=IN_PROGRESS ;;
      missing-secret) jq '.components["com.spokehub.OnsiteAgent"].configurationUpdate.merge |=
        (fromjson | del(.OnsiteAgentPrivateKey) | tojson)' "$fixture/base" >"$fixture/current" ;;
      old-version) jq '.components["com.spokehub.OnsiteAgent"].componentVersion="0.3.0"' "$fixture/base" >"$fixture/current" ;;
      bad-key) new_key=invalid ;;
    esac
    update_client_key
  ) >"$fixture/output" 2>&1; then echo "Unexpected success: $failure" >&2; exit 1; fi
  [[ ! -e "$fixture/created" ]]
done
[[ -z $(ls -A "$TMPDIR") ]]
if (main --update-client-key unexpected) >/dev/null 2>&1; then exit 1; fi
echo 'Key rotation checks passed.'
