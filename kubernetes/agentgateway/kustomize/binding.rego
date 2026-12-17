package mcp.binding

import rego.v1

default allow := false

# RFC 8705 uses the SHA-256 digest of the DER-encoded client certificate.
allow if {
    leaf := crypto.x509.parse_certificates(input.certificate)[0]
    digest := crypto.sha256(base64.decode(leaf.Raw))
    base64url.encode_no_pad(hex.decode(digest)) == input.thumbprint
}
