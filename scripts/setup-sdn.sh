#!/bin/bash
set -e

BR="campus-sdn"
NS="sdn-client"

sudo -v

NET_ID=$(docker network inspect campus-client -f '{{.Id}}')
DOCKER_BR="br-${NET_ID:0:12}"

sudo ovs-vsctl --may-exist add-br "$BR"
sudo ovs-vsctl set bridge "$BR" protocols=OpenFlow13
sudo ovs-vsctl set-fail-mode "$BR" secure
sudo ip link set "$BR" up

if ! sudo ip netns list | grep -q "^sdn-client\b"; then
    sudo ip netns add "$NS"
fi

if ! ip link show sdn-client-ovs >/dev/null 2>&1; then
    sudo ip link add sdn-client-veth type veth peer name sdn-client-ovs
    sudo ip link set sdn-client-veth netns "$NS"
fi

if ! ip link show sdn-up >/dev/null 2>&1; then
    sudo ip link add sdn-up type veth peer name sdn-dock
fi

sudo ip link set sdn-dock master "$DOCKER_BR"
sudo ip link set sdn-dock up

sudo ovs-vsctl --may-exist add-port "$BR" sdn-client-ovs \
    -- set Interface sdn-client-ovs ofport_request=1

sudo ovs-vsctl --may-exist add-port "$BR" sdn-up \
    -- set Interface sdn-up ofport_request=2

sudo ip link set sdn-client-ovs up
sudo ip link set sdn-up up

sudo ip netns exec "$NS" ip link set lo up
sudo ip netns exec "$NS" ip link set sdn-client-veth up

sudo ip netns exec "$NS" ip addr replace \
    10.10.1.20/24 dev sdn-client-veth

sudo ip netns exec "$NS" ip route replace \
    default via 10.10.1.254

sudo ovs-ofctl -O OpenFlow13 add-flow "$BR" \
    "priority=100,in_port=1,actions=output:2"

sudo ovs-ofctl -O OpenFlow13 add-flow "$BR" \
    "priority=100,in_port=2,actions=output:1"

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)

"$SCRIPT_DIR/sdnctl.sh" unblock-api
"$SCRIPT_DIR/sdnctl.sh" selective

echo "SDN topology setup complete."
