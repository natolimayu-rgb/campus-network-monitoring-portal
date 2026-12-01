#!/bin/bash

BR="campus-sdn"

ofctl() {
    sudo ovs-ofctl -O OpenFlow13 "$@"
}

case "$1" in

    permit)
        ofctl del-flows "$BR" "cookie=0x10/0xffffffffffffffff"
        ofctl del-flows "$BR" "cookie=0x55/0xffffffffffffffff"
        echo "SDN forwarding policy cleared. Existing forwarding rules preserved."
        ;;

    selective)
        ofctl del-flows "$BR" "cookie=0x10/0xffffffffffffffff"

        ofctl add-flow "$BR" \
        "cookie=0x10,priority=300,in_port=1,ip,tcp,nw_dst=10.10.3.20,tp_dst=6379,actions=drop"

        ofctl add-flow "$BR" \
        "cookie=0x10,priority=200,in_port=1,ip,tcp,nw_dst=10.10.2.10,tp_dst=8000,actions=output:2"

        echo "Selective SDN policy installed."
        echo "API traffic allowed; Redis traffic blocked."
        ;;

    block-api)
        ofctl del-flows "$BR" "cookie=0x55/0xffffffffffffffff"

        ofctl add-flow "$BR" \
        "cookie=0x55,priority=400,in_port=1,ip,tcp,nw_dst=10.10.2.10,tp_dst=8000,actions=drop"

        echo "API traffic blocked by SDN."
        ;;

    unblock-api)
        ofctl del-flows "$BR" "cookie=0x55/0xffffffffffffffff"
        echo "Temporary API block removed."
        ;;

    status)
        ofctl dump-flows "$BR"
        ;;

    *)
        echo "Usage: $0 {permit|selective|block-api|unblock-api|status}"
        exit 1
        ;;
esac
