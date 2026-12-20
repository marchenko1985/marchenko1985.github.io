package wireguard

import (
	"errors"
	"fmt"
	"io"
	"net/netip"
	"os"
	"os/exec"
	"strings"
)

type Peer struct {
	PublicKey           string
	PresharedKey        string
	Endpoint            string
	AllowedIPs          string
	LatestHandshake     string
	TransferRX          string
	TransferTX          string
	PersistentKeepalive string
}

type WireGuard struct {
	cidr             string
	serverPrivateIP  string
	serverPublicIP   string
	serverPrivateKey string
	serverPublicKey  string
	dns              string
	allowedIPs       string
	port             string
}

type PeerConfig struct {
	ClientPrivateIP     string
	ClientPrivateKey    string
	DNS                 string
	ServerPublicKey     string
	ServerPublicIP      string
	ServerPort          string
	AllowedIPs          string
	PersistentKeepalive bool
}

func NewWireGuard(cidr string, serverPrivateKey string, serverPublicKey string, serverPublicIP string, dns string, allowedIPs string) (*WireGuard, error) {
	if !netip.MustParsePrefix(cidr).IsValid() {
		return nil, errors.New("invalid cidr")
	}
	if !netip.MustParsePrefix(cidr).Addr().Next().Is4() {
		return nil, errors.New("non ip4 cidr")
	}
	serverPrivateIP := netip.MustParsePrefix(cidr).Addr().Next().String()

	_, err := exec.Command("ip", "link", "add", "wg0", "type", "wireguard").Output()
	if err != nil {
		return nil, err
	}

	_, err = exec.Command("ip", "-4", "address", "add", serverPrivateIP, "dev", "wg0").Output()
	if err != nil {
		return nil, err
	}

	_, err = exec.Command("ip", "link", "set", "mtu", "1420", "up", "dev", "wg0").Output()
	if err != nil {
		return nil, err
	}

	_, err = exec.Command("ip", "-4", "route", "add", cidr, "dev", "wg0").Output()
	if err != nil {
		return nil, err
	}

	_, err = exec.Command("iptables", "-A", "FORWARD", "-i", "wg0", "-j", "ACCEPT").Output()
	if err != nil {
		return nil, err
	}

	_, err = exec.Command("iptables", "-A", "FORWARD", "-o", "wg0", "-j", "ACCEPT").Output()
	if err != nil {
		return nil, err
	}

	_, err = exec.Command("iptables", "-t", "nat", "-A", "POSTROUTING", "-o", "eth0", "-j", "MASQUERADE").Output()
	if err != nil {
		return nil, err
	}

	// TODO: server keys should be stored and passed here as parameters
	// serverPrivateKey, serverPublicKey, err := generateWireGuardKeys()
	// if err != nil {
	// 	return nil, err
	// }
	os.WriteFile("/etc/wireguard/server.privatekey", []byte(serverPrivateKey), 0600)

	_, err = exec.Command("wg", "set", "wg0", "listen-port", "51820", "private-key", "/etc/wireguard/server.privatekey").Output()
	if err != nil {
		return nil, err
	}

	return &WireGuard{
		cidr:             cidr,
		serverPrivateIP:  serverPrivateIP,
		serverPublicIP:   serverPublicIP,
		serverPrivateKey: serverPrivateKey,
		serverPublicKey:  serverPublicKey,
		dns:              dns,
		allowedIPs:       allowedIPs,
		port:             "51820",
	}, nil
}

func (w *WireGuard) ListPeers() (peers []Peer, err error) {
	b, err := exec.Command("wg", "show", "wg0", "dump").Output()
	if err != nil {
		return peers, err
	}
	for idx, line := range strings.Split(strings.Trim(string(b), "\n"), "\n") {
		if idx == 0 {
			continue
		}
		cells := strings.Split(line, "\t")
		peers = append(peers, Peer{
			PublicKey:           cells[0],
			PresharedKey:        cells[1],
			Endpoint:            cells[2],
			AllowedIPs:          cells[3],
			LatestHandshake:     cells[4],
			TransferRX:          cells[5],
			TransferTX:          cells[6],
			PersistentKeepalive: cells[7],
		})
	}
	return peers, err
}

func (w *WireGuard) AddPeer2() (privateKey string, publicKey string, ip string, err error) {
	ip, err = w.getNextIP()
	if err != nil {
		return "", "", "", err
	}

	privateKey, publicKey, err = GenerateWireGuardKeys()
	if err != nil {
		return "", "", "", err
	}

	_, err = exec.Command("wg", "set", "wg0", "peer", publicKey, "allowed-ips", ip).Output()
	if err != nil {
		return "", "", "", err
	}
	return privateKey, publicKey, ip, nil
}

func (w *WireGuard) AddPeer() (c PeerConfig, err error) {
	ip, err := w.getNextIP()
	if err != nil {
		return c, err
	}

	privateKey, publicKey, err := GenerateWireGuardKeys()
	if err != nil {
		return c, err
	}

	_, err = exec.Command("wg", "set", "wg0", "peer", publicKey, "allowed-ips", ip).Output()
	if err != nil {
		return c, err
	}
	return PeerConfig{
		ClientPrivateIP:     ip,
		ClientPrivateKey:    privateKey,
		DNS:                 w.dns,
		ServerPublicKey:     w.serverPublicKey,
		ServerPublicIP:      w.serverPublicIP,
		ServerPort:          w.port,
		AllowedIPs:          w.allowedIPs,
		PersistentKeepalive: true,
	}, nil
}

func (w *WireGuard) RemovePeer(peerPublicKey string) error {
	_, err := exec.Command("wg", "set", "wg0", "peer", peerPublicKey, "remove").Output()
	if err != nil {
		return err
	}
	return nil
}

func (w *WireGuard) getNextIP() (IP string, err error) {
	takenIPAddresses, err := w.ListPeers()
	if err != nil {
		return "", err
	}

	allIPAddresses, err := getAllIPAddressesFor(w.cidr)
	if err != nil {
		return "", err
	}

	for _, addr := range allIPAddresses {
		IP = fmt.Sprintf("%s/32", addr.String())
		if IP == fmt.Sprintf("%s/32", w.serverPrivateIP) {
			continue
		}
		found := false
		for _, peer := range takenIPAddresses {
			if peer.AllowedIPs == IP {
				found = true
				break
			}
		}
		if !found {
			return IP, err
		}
	}
	return "", errors.New("can not find next IP")
}

func GenerateWireGuardKeys() (privateKey string, publicKey string, err error) {
	b, err := exec.Command("wg", "genkey").Output()
	if err != nil {
		return "", "", err
	}
	privateKey = strings.Trim(string(b), "\n")

	c := exec.Command("wg", "pubkey")
	stdin, err := c.StdinPipe()
	if err != nil {
		return "", "", err
	}
	go func() {
		defer stdin.Close()
		io.WriteString(stdin, privateKey)
	}()
	b, err = c.CombinedOutput()
	if err != nil {
		return "", "", err
	}
	publicKey = strings.TrimSuffix(string(b), "\n")

	return privateKey, publicKey, nil
}

// https://gist.github.com/kotakanbe/d3059af990252ba89a82?permalink_comment_id=4105265#gistcomment-4105265
func getAllIPAddressesFor(cidr string) ([]netip.Addr, error) {
	prefix, err := netip.ParsePrefix(cidr)
	if err != nil {
		panic(err)
	}

	var ips []netip.Addr
	for addr := prefix.Addr(); prefix.Contains(addr); addr = addr.Next() {
		ips = append(ips, addr)
	}

	if len(ips) < 2 {
		return ips, nil
	}

	return ips[1 : len(ips)-1], nil
}

func (c PeerConfig) String() string {
	s := "[Interface]\n"
	s += fmt.Sprintf("Address = %s\n", c.ClientPrivateIP)
	s += fmt.Sprintf("PrivateKey = %s\n", c.ClientPrivateKey)
	if c.DNS != "" {
		s += fmt.Sprintf("DNS = %s\n", c.DNS)
	}
	s += "\n[Peer]\n"
	s += fmt.Sprintf("PublicKey = %s\n", c.ServerPublicKey)
	s += fmt.Sprintf("Endpoint = %s:%s\n", c.ServerPublicIP, c.ServerPort)
	if c.AllowedIPs != "" {
		s += fmt.Sprintf("AllowedIPs = %s\n", c.AllowedIPs)
	} else {
		s += "AllowedIPs = 0.0.0.0/0\n"
	}
	if c.PersistentKeepalive {
		s += "PersistentKeepalive = 25\n"
	}
	return s
}
