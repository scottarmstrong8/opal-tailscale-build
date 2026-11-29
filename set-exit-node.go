package main

import (
	"context"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"strings"
	"time"
)

func main() {
	if len(os.Args) != 2 {
		fmt.Fprintf(os.Stderr, "Usage: %s <exit-node-tailscale-ip>\n", os.Args[0])
		os.Exit(2)
	}
	exitNodeIP := net.ParseIP(os.Args[1])
	if exitNodeIP == nil {
		fmt.Fprintln(os.Stderr, "Error: exit-node address must be a valid IP address")
		os.Exit(2)
	}

	socket := "/tmp/tailscaled.sock"
	transport := &http.Transport{
		DialContext: func(ctx context.Context, network, addr string) (net.Conn, error) {
			return net.Dial("unix", socket)
		},
	}
	client := &http.Client{Transport: transport, Timeout: 20 * time.Second}

	body := fmt.Sprintf(
		`{"ExitNodeIP":%q,"ExitNodeIPSet":true,"ExitNodeAllowLANAccess":true,"ExitNodeAllowLANAccessSet":true}`,
		exitNodeIP.String(),
	)
	req, err := http.NewRequest("PATCH", "http://local-tailscaled.sock/localapi/v0/prefs", strings.NewReader(body))
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	req.Header.Set("Content-Type", "application/json")

	resp, err := client.Do(req)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	defer resp.Body.Close()

	result, _ := io.ReadAll(resp.Body)
	fmt.Printf("HTTP status: %s\n%s\n", resp.Status, result)
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		os.Exit(1)
	}
}
