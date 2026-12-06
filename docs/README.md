# About athenz-distribution repository

The documents describe the varieties of use-cases to implement authorization between pods inside a cluster.

# Introduction

[Athenz](http://www.athenz.io) is an open-source project, currently a CNCF sandbox project, that provides:

- **Authentication** using SPIFFE-compatible X.509 certificates or OAuth 2.0-based access tokens.
- **Authorization** through role-based access control (RBAC) for cloud workloads, including Kubernetes.

| Centralized Access Control | De-centralized Access Control |
| ----------------------------- | -------------------------- |
| [![](https://img.plantuml.biz/plantuml/svg/RLHDRnCn4BtxLups18TDAT03FKHD0nL58A9ago9rU_2k9ud5nbxiMG95_U-CFpPHf1uYJMRcpJo_P--L9-bes7M2R0zaeR54TWTAEsn9MoC4QUeGYZaQShBJJwXWrhReFSmjfsnN225RiWwA6ySPDDoWTjeK83siPGZ7XclP_ZojDoVrUsnWXUwtRX7kFBhOCd0WH2kTWc96MpHFCIrZ2Fy4WB4A4_ZkDa7q8RlyjAfWjaXvsOU2aYGRwRduCKUng1hnFEvPvvEaCup7EkwQTvhrW5dVTxgLGQZOsSOMW8UZ4dt_62iHa8hf4B3I2dbRBFiKS_tvIA99QcMTad972alqTd0iL10iI-N7_Nd5mja_V-E2FaIfTZ0XKtDvqBXyq50wlTbIEOs2yGzAPVU6_xD68lXnI1oqkOm6U4sOhqSXalTG3drPSYlFlGoqDzeJkjfa3RFVXMXUQlycZTnWRVALMw3RQU-3ta9aqQ3iS4qH4wWow7m2DqZjjZRVPmDjn_jQMJvtRQHHPvRt_vXSlFa0cSKS7Ubry9AP9BFotEbeJfZyTW9BbAesSHQaKI-3eq21L9G-WDzDHYRXeIKNQhFNpF1pLIrMhtRLrzLPelpbldfTY0GzZihdUp-1s3NIk0tlqFVfnPwYfWTx0_22XR5k7sxN4dyDwAasUWrXbdNXQREg6VsmrKgXUSocNp7Ny9du3m00)](https://editor.plantuml.com/uml/RLHDRnCn4BtxLups18TDAT03FKHD0nL58A9ago9rU_2k9ud5nbxiMG95_U-CFpPHf1uYJMRcpJo_P--L9-bes7M2R0zaeR54TWTAEsn9MoC4QUeGYZaQShBJJwXWrhReFSmjfsnN225RiWwA6ySPDDoWTjeK83siPGZ7XclP_ZojDoVrUsnWXUwtRX7kFBhOCd0WH2kTWc96MpHFCIrZ2Fy4WB4A4_ZkDa7q8RlyjAfWjaXvsOU2aYGRwRduCKUng1hnFEvPvvEaCup7EkwQTvhrW5dVTxgLGQZOsSOMW8UZ4dt_62iHa8hf4B3I2dbRBFiKS_tvIA99QcMTad972alqTd0iL10iI-N7_Nd5mja_V-E2FaIfTZ0XKtDvqBXyq50wlTbIEOs2yGzAPVU6_xD68lXnI1oqkOm6U4sOhqSXalTG3drPSYlFlGoqDzeJkjfa3RFVXMXUQlycZTnWRVALMw3RQU-3ta9aqQ3iS4qH4wWow7m2DqZjjZRVPmDjn_jQMJvtRQHHPvRt_vXSlFa0cSKS7Ubry9AP9BFotEbeJfZyTW9BbAesSHQaKI-3eq21L9G-WDzDHYRXeIKNQhFNpF1pLIrMhtRLrzLPelpbldfTY0GzZihdUp-1s3NIk0tlqFVfnPwYfWTx0_22XR5k7sxN4dyDwAasUWrXbdNXQREg6VsmrKgXUSocNp7Ny9du3m00) | [![](https://img.plantuml.biz/plantuml/svg/RLHDRzim3BthLn0-RGUx--fXFGJDiXNRi651ug83wXvaYuc5Ef8doUkIelzzr8ST1CZ104toaO-FjA-juyODkuuvtOFJK6ldz0w4DDWugHLZJheE8VkCUOFA6Tx90mgODmrQ2mjDBjrbZF76QGFPZI4FAaeGEwaou1Ost9jZmYVUF9x6wvFu7TQmHlDNDWYt5ar86SXWhE56G3PtBQf3SFDWmZC3K5fW1Dz-Yn0vULTVrYNCbz7FUnyGtF6QMpzNia9GrEnbxBD9ayGPnh6ElHQT93rWtlUTRBZNAcGs8GNW_gX4tp-4I034O1m2rb8WTGjX6ssAlnn9r56jf5DKxaXXXLOFXeJoWYMfxDW_jLWQ_MyV6lJUYh5f2OcQION6veE4tCXjw_9P48mUo8L-KlHE6Z6_ZyanQNCL5c2bmtGU6OkxXtpeyvnIgUwLfxsLrg6fLD8mxJjZzRdqdrpnBLOgdTmIpKvQw_LcB8a6UOSR5p2UAe7U5d23hcahzMi-k7QyrrBJt9NYIbnewl-xk7pp4HAB1HedDtwNn2GkAzMTZSlnbTyLi48kAXLgGInr7Xm4ygI2z1xylXYP-6yjRg5IJv8OVYtBvVhLhlonleYKlz-LhpCMeOKlLHJ5D1-f8BMWVbst7oVrA6ta8HmZB3NTvNuiS8RB1-9oWbYqs3oU0cRJQNZ49OcgpPE_p1N-6T2wIidDL0K5RIIXxrif1Ag7T33NDAV_o_m7)](https://editor.plantuml.com/uml/RLHDRzim3BthLn0-RGUx--fXFGJDiXNRi651ug83wXvaYuc5Ef8doUkIelzzr8ST1CZ104toaO-FjA-juyODkuuvtOFJK6ldz0w4DDWugHLZJheE8VkCUOFA6Tx90mgODmrQ2mjDBjrbZF76QGFPZI4FAaeGEwaou1Ost9jZmYVUF9x6wvFu7TQmHlDNDWYt5ar86SXWhE56G3PtBQf3SFDWmZC3K5fW1Dz-Yn0vULTVrYNCbz7FUnyGtF6QMpzNia9GrEnbxBD9ayGPnh6ElHQT93rWtlUTRBZNAcGs8GNW_gX4tp-4I034O1m2rb8WTGjX6ssAlnn9r56jf5DKxaXXXLOFXeJoWYMfxDW_jLWQ_MyV6lJUYh5f2OcQION6veE4tCXjw_9P48mUo8L-KlHE6Z6_ZyanQNCL5c2bmtGU6OkxXtpeyvnIgUwLfxsLrg6fLD8mxJjZzRdqdrpnBLOgdTmIpKvQw_LcB8a6UOSR5p2UAe7U5d23hcahzMi-k7QyrrBJt9NYIbnewl-xk7pp4HAB1HedDtwNn2GkAzMTZSlnbTyLi48kAXLgGInr7Xm4ygI2z1xylXYP-6yjRg5IJv8OVYtBvVhLhlonleYKlz-LhpCMeOKlLHJ5D1-f8BMWVbst7oVrA6ta8HmZB3NTvNuiS8RB1-9oWbYqs3oU0cRJQNZ49OcgpPE_p1N-6T2wIidDL0K5RIIXxrif1Ag7T33NDAV_o_m7) |

# Why Athenz?

In multi-cluster or multi-cloud environments, precise and frequently configurable access control policies are crucial. Athenz simplifies this process with:

- **Web UI, CLI, and REST API** for managing policies.
- **Dynamic distribution** of credentials and policies to workloads via Athenz agents.
- **Single Source of Truth** of workload identities and access management.

## Getting Started with Athenz

Athenz is a powerful solution, but getting started should be straightforward!
Many new users find the initial setup complex, making experimentation difficult.

This repository is here to **simplify the process** and help you:

- **Set up Athenz quickly** with step-by-step guidance.
- **Understand core concepts** through practical examples.
- **Integrate Athenz with Kubernetes and Envoy proxy** seamlessly.

Start exploring today and take full control of your cloud access management with Athenz!

# Athenz packages

- [List of Athenz package distribution](DISTRIBUTIONS.md)

## Pull request checks and Dependabot auto-merge

[Validate pull requests](../.github/workflows/pull-request.yaml) runs the checks
that apply to the changes in each PR targeting `main`. Its final `build` job
reports success to branch protection after those checks succeed.

[Enable auto-merge for Dependabot](../.github/workflows/dependabot-auto-merge.yaml)
queues a squash merge for Dependabot PRs from this repository. GitHub merges
them after the required `build` check and any other branch protection
requirements are satisfied. Enable **Allow auto-merge** and **Allow squash
merging** under **Settings → General → Pull Requests**, and keep the
GitHub Actions `build` status check required on `main`.

# Explore the full showcase on Kubernetes

- [Showcases for Kubernetes](SHOWCASES_KUBERNETES.md)

[![](https://img.plantuml.biz/plantuml/svg/ZLPDRzGm4BtxLupIIpaifGSESAZwWOGgYbHH2eAoGexZDgQEdTgJRdVH_dV67yac_T2oXrt7Vk_D6tiysKEFt67NQARbDG9QSEgcHgYKamALDOoXGYsXEC9QcXLSUWaddBwiWKzTAPsHA7t161TetHZc2k0UEXem-XA1KtoN9Hmxk-XNopJU03BzvEmqhWkj61FQTXKKcsWqtNaC4dyPWE2k6eXEQewo0jBhdC8b2DkqraY3Fg739p64MxQtAeLni7CMylxef3G33i3OIlR8cRVNMFicCVm81N2L8FCa5eRZnKoCgtayBA_Pz7USJOp4KsB9tx7kv1Dx2J7hKYxTr5ZOySlJ6BfJJw8-abWrVaR7SPzFPpML-ldv8keGQgiGJeJmaT3NB8HRXQeo2bJbHA7YoCjnlNmuBYO02a8kVoSBlqoFx-rNvICileJ5ANQzvTnIgRREtgigvquF-V1-IAtjugNZ8uAXgxQSJTdJdSlfdcOid6ViF4UA3yzwN0ytnKblEoVe1YzCZX97sUMvChSvwCGVxx2sJgruw0h1vCCorUUcIgwEnfXWxc4PdGNkgWTzwUDVn1sFWDuJUsgNMW0b2xnjjH9HE5r03ZlVbDKIdpERI0cuiNUIf8usKlFSP6Xw57hDGaDoC3le6nIyXyAsqXIidvZHOgV2lBQ2wzfwyYY4z1vsQyJsLJ5ea7x0oGSfmhXWOIBmgHB30cyLfQDr8iRDGAApRe9oabTx2-ffieyZh45dDRIMqbbcDX6fQCV4QucYtiff0YUHwB8HRRXZcRbGMCDki_HtUXm3_mi-uFiQZNaZzN9CjRAGPMtjxQCa3d8p3MWX7QhhS6uIlBenogWRsggxZZGsj8mdPcwqWVeKtjuAlxyVZENoohbizklXzTitxo041Mug-BCWLeCwn8ZLl9MHKFq-Jwa7Gy57kdMBKEhz3QFNLs-KtiURykhhQh0S3on9aaoZ1BMQqCOKwOPfivSMwHtOT2QNVFAo5n8Ag-CzkAfLHPrbFZedDXWTh-ORmmwbgS9_Xty0)](https://editor.plantuml.com/uml/ZLPDRzGm4BtxLupIIpaifGSESAZwWOGgYbHH2eAoGexZDgQEdTgJRdVH_dV67yac_T2oXrt7Vk_D6tiysKEFt67NQARbDG9QSEgcHgYKamALDOoXGYsXEC9QcXLSUWaddBwiWKzTAPsHA7t161TetHZc2k0UEXem-XA1KtoN9Hmxk-XNopJU03BzvEmqhWkj61FQTXKKcsWqtNaC4dyPWE2k6eXEQewo0jBhdC8b2DkqraY3Fg739p64MxQtAeLni7CMylxef3G33i3OIlR8cRVNMFicCVm81N2L8FCa5eRZnKoCgtayBA_Pz7USJOp4KsB9tx7kv1Dx2J7hKYxTr5ZOySlJ6BfJJw8-abWrVaR7SPzFPpML-ldv8keGQgiGJeJmaT3NB8HRXQeo2bJbHA7YoCjnlNmuBYO02a8kVoSBlqoFx-rNvICileJ5ANQzvTnIgRREtgigvquF-V1-IAtjugNZ8uAXgxQSJTdJdSlfdcOid6ViF4UA3yzwN0ytnKblEoVe1YzCZX97sUMvChSvwCGVxx2sJgruw0h1vCCorUUcIgwEnfXWxc4PdGNkgWTzwUDVn1sFWDuJUsgNMW0b2xnjjH9HE5r03ZlVbDKIdpERI0cuiNUIf8usKlFSP6Xw57hDGaDoC3le6nIyXyAsqXIidvZHOgV2lBQ2wzfwyYY4z1vsQyJsLJ5ea7x0oGSfmhXWOIBmgHB30cyLfQDr8iRDGAApRe9oabTx2-ffieyZh45dDRIMqbbcDX6fQCV4QucYtiff0YUHwB8HRRXZcRbGMCDki_HtUXm3_mi-uFiQZNaZzN9CjRAGPMtjxQCa3d8p3MWX7QhhS6uIlBenogWRsggxZZGsj8mdPcwqWVeKtjuAlxyVZENoohbizklXzTitxo041Mug-BCWLeCwn8ZLl9MHKFq-Jwa7Gy57kdMBKEhz3QFNLs-KtiURykhhQh0S3on9aaoZ1BMQqCOKwOPfivSMwHtOT2QNVFAo5n8Ag-CzkAfLHPrbFZedDXWTh-ORmmwbgS9_Xty0)

# Learn More

Visit the official Athenz website: [www.athenz.io](http://www.athenz.io)

## Learn how to use Athenz in practice

- [How to generate keys and certificates](CERTIFICATES.md)

- [CLI instruction](CLI.md)

- [How to generate keys and retrieve certificates (**Identity Provisioning**)](IDENTITYPROVISIONING.md)

- [Envoy Ambassador Instruction for Kubernetes](ENVOY.md)

