# Join a ZeroTier network and list every assigned member address

Joining from the local client and authorizing the member in the controller are separate steps. With the ZeroTier service running, substitute the network ID and check the status after approving the device in [Central](https://my.zerotier.com/).

```bash
sudo zerotier-cli join NETWORK_ID
sudo zerotier-cli listnetworks
```

The [Central v1 API](https://docs.zerotier.com/central/v1/) uses an account API token. Keep it separate from the local service token. With `ZT_TOKEN` and `NETWORK_ID` supplied privately, list the networks and members.

```bash
api=https://api.zerotier.com/api/v1
curl -fsS -H "Authorization: Bearer $ZT_TOKEN" "$api/network" | jq '.[].id'
curl -fsS -H "Authorization: Bearer $ZT_TOKEN" "$api/network/$NETWORK_ID/member" |
  jq '.[] | {name, authorized: .config.authorized, ips: (.config.ipAssignments // [])}'
```

The first version displayed only `ipAssignments[0]`. Returning the array keeps extra addresses and distinguishes a member with no assignment from one omitted by the query.
