# Phoria 3.6 directory listener

Python 3 standard library, no third-party packages required. This is a room listing service, not a simulation host or a relay.

For a public service, obtain a valid TLS certificate for your domain and launch:

    python3 listener.py --bind 0.0.0.0 --port 8443 --cert fullchain.pem --key privkey.pem

In Phoria, go to Servers, enter your HTTPS URL (e.g. https://directory.example.com:8443), save it, and publish your room. Other players use the same URL and Join. Open TCP 8443 for the directory and forward the host game's UDP port (default 24560) to the game-host device. Use a public reachable host address. Carrier-grade NAT may prevent direct connection; no relay or NAT punch-through is implemented.

For a local development test, run `python3 listener.py` (loopback HTTP only). Run `python3 listener-test.py` to validate registration, ownership, listing, protocol filtering, and expiry. Room registrations expire after 65 seconds. Restarting clears the in-memory listing. Protocol 6 is used by the new client.
