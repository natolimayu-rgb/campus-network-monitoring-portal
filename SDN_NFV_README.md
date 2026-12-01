# Campus Network Monitoring Portal
## SDN and NFV Extension

### 1. Project Overview

This project extends the original Campus Network Monitoring
Portal with Software-Defined Networking (SDN) and
Network Function Virtualization (NFV).

The original FastAPI application, Redis database,
Docker networks, HTTPS security and CIC-IDS2017
dataset are preserved.

### 2. Technologies

- Ubuntu Linux
- Docker and Docker Compose
- FastAPI and Redis
- Open vSwitch
- OpenFlow 1.3
- Linux network namespaces
- iptables virtual firewall
- Python and Bash
- tcpdump and curl

### 3. Network Architecture

Traffic follows this path:

SDN Client (10.10.1.20)
    |
Open vSwitch (campus-sdn)
    |
Docker Client Network (10.10.1.0/24)
    |
NFV Virtual Firewall / Router
    |
FastAPI Server (10.10.2.10:8000)
    |
Redis Database (10.10.3.20:6379)

The SDN policy script programs OpenFlow forwarding rules.
The virtual firewall performs filtering, NAT and monitoring.

### 4. Install Dependencies

    sudo apt update
    sudo apt install -y openvswitch-switch iproute2 curl tcpdump openssl

Docker and Docker Compose must also be installed.

### 5. Create Docker Networks

If the networks do not already exist:

    docker network create --subnet 10.10.1.0/24 campus-client
    docker network create --subnet 10.10.2.0/24 campus-app
    docker network create --subnet 10.10.3.0/24 campus-database

### 6. Generate TLS Certificates

If certificates are not already available:

    mkdir -p certs
    openssl req -x509 -nodes -newkey rsa:2048 \
      -keyout certs/server.key \
      -out certs/server.crt \
      -days 365 \
      -subj "/CN=10.10.2.10" \
      -addext "subjectAltName=IP:10.10.2.10"

Certificates are intended for laboratory use.

### 7. Dataset

Dataset: CIC-IDS2017

Source:
https://www.unb.ca/cic/datasets/ids-2017.html

Place the following CSV file in the data directory:

Friday-WorkingHours-Afternoon-PortScan.pcap_ISCX.csv

The original application uses 5,000 imported records:
- 2,500 BENIGN records
- 2,500 PortScan records

### 8. Start the Application

    docker compose up -d --build
    docker compose ps

Create the baseline client if it does not exist:

    docker run -d --name campus-client-test \
      --network campus-client --ip 10.10.1.10 \
      --cap-add NET_ADMIN alpine:3.22 sleep infinity

    docker exec campus-client-test apk add --no-cache curl iproute2 iputils

Configure its default route:

    docker exec campus-client-test ip route replace default via 10.10.1.254

Verify baseline connectivity:

    docker exec campus-client-test curl -k \
      https://10.10.2.10:8000/health

### 9. Enable SDN

    chmod +x scripts/*.sh
    ./scripts/setup-sdn.sh

Verify connectivity:

    sudo ip netns exec sdn-client curl -k \
      https://10.10.2.10:8000/health

### 10. Programmable SDN Policies

Display OpenFlow rules:

    ./scripts/sdnctl.sh status

Enable selective forwarding:

    ./scripts/sdnctl.sh selective

Temporarily block API traffic:

    ./scripts/sdnctl.sh block-api

Restore API connectivity:

    ./scripts/sdnctl.sh unblock-api

### 11. NFV Verification

Inspect virtual firewall rules and counters:

    docker exec campus-router iptables -L FORWARD -n -v

The virtual firewall provides:
- Traffic filtering
- Network address translation
- Connection tracking
- SDN-client HTTPS monitoring
- Protection against direct client access to Redis

### 12. Experimental Results

| Metric | Baseline | SDN/NFV Enabled |
|---|---|---|
| Average application response | 7.62 ms | 7.50 ms |
| Gateway RTT | 0.352 ms | 0.509 ms |
| Gateway packet loss | 0% | 0% |
| Application goodput | 2.07 MB/s | 2.18 MB/s |
| Successful HTTPS requests | 30/30 | 30/30 |

Measured SDN policy recovery time: 68 ms.

The results demonstrate continued application availability
with small observed performance differences. They do not
establish a statistically significant performance improvement.

### 13. Experimental Evidence

All extension evidence is stored in:

    evidence/sdn-nfv/

The directory includes performance measurements,
OpenFlow rules, firewall counters, packet captures,
failure and recovery tests, and final topology evidence.

### 14. Implementation Limitations

- SDN uses local OpenFlow policy automation rather
  than a standalone controller.
- NFV extends the existing containerized virtual firewall.
- The monitoring rule matched traffic, but kernel log
  messages were not observed.
- Baseline measurements retain the original firewall.
- The automated setup script passed syntax validation,
  but a complete fresh deployment has not been verified.
- The updated firewall startup configuration has not
  been tested after rebuilding the router.


### Dataset Setup

Follow the dataset setup and import instructions in the original [README.md](README.md). This extension uses the same CIC-IDS2017 dataset.

### 15. Reproduce Experiments

Run the following commands on the Ubuntu VM.

Baseline application response time:

    for i in $(seq 1 30); do
        docker exec campus-client-test curl -ks \
          -o /dev/null -w '%{http_code} %{time_total}\n' \
          https://10.10.2.10:8000/health
    done

SDN-enabled application response time:

    ./scripts/sdnctl.sh selective

    for i in $(seq 1 30); do
        sudo ip netns exec sdn-client curl -ks \
          -o /dev/null -w '%{http_code} %{time_total}\n' \
          https://10.10.2.10:8000/health
    done

Gateway RTT and packet loss:

    docker exec campus-client-test ping -c 10 10.10.1.254
    sudo ip netns exec sdn-client ping -c 10 10.10.1.254

SDN blocking and recovery:

    ./scripts/sdnctl.sh block-api
    sudo ip netns exec sdn-client curl -k --connect-timeout 3 \
      https://10.10.2.10:8000/health

    ./scripts/sdnctl.sh unblock-api
    sudo ip netns exec sdn-client curl -k \
      https://10.10.2.10:8000/health

Experimental results and packet captures are stored
in evidence/sdn-nfv/.

### 16. Teardown

Run only after completing all demonstrations:

    sudo ip netns del sdn-client
    sudo ovs-vsctl --if-exists del-br campus-sdn
    sudo ip link del sdn-up
    docker stop campus-client-test
    docker compose down

These commands remove the SDN topology and stop
the application while preserving Redis volumes.

