# Give an AKS application access to Elasticsearch with Microsoft Entra tokens

My goal was to remove the long-lived Elastic API key from a service. A Kibana browser sign-in does not automatically authenticate an Elasticsearch REST client. Our deployment used a JWT realm and a mapping from an Entra identity to an Elasticsearch role.

## Follow the request

1. A [federated Kubernetes service account](../../03/passwordless-journey/README.md) lets the pod acquire an Entra access token. The Azure.Identity request used `api://elastic-dev/.default`. This identifies the registered resource. Check the actual audience in the issued access token.
2. The client sends `Authorization: Bearer <access-token>` to the trusted Elasticsearch endpoint over TLS. The client in this experiment used an `AuthorizationHeader` implementation to fetch a current token. See the [NEST 7 workaround](../nest-elasticsearch7-paswordless-workaround/README.md) for the earlier client.
3. The JWT realm validates the trusted issuer, signature, audience and lifetime. It maps a configured claim to the Elasticsearch principal. Check whether the realm also requires separate client authentication.
4. Role mappings decide which indices that principal may access. A valid token alone grants no search rights.

## Terraform dependencies

The original configuration created a user-assigned managed identity, a federated credential and a Kubernetes ServiceAccount annotated with the managed identity’s client ID. The app role assignment used the identity’s **principal object ID** and the Elastic resource service principal. The sample’s zero role ID was a default assignment. Use the actual application role ID when the registration defines roles.

On the Elastic side, `elasticstack_elasticsearch_security_role` defines index privileges. `elasticstack_elasticsearch_security_role_mapping` assigned the role by username. This only works when the configured principal claim produces that exact object ID. Restrict the mapping to the intended realm and start with read access to a test index.

Use `GET /_security/_authenticate` to check the resolved principal privately. For a 401 check trust, expiry and the realm configuration. For a 403 check role mapping and index privileges. Verify that another index remains inaccessible.
