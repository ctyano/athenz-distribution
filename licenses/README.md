# License and source notices

Athenz is copyright The Athenz Authors and is distributed under Apache-2.0.
The Web UI and version-specific syncer POM overlays identify modifications by
`ctyano <ctyano@duck.com>`.
The Athenz version is recorded in the package version or the OCI image
metadata. The [Athenz repository](https://github.com/AthenZ/athenz) provides
the source for each `v<version>` release. For source builds, use the repository
and ref selected through `TRACKING_GIT_REPO` and `TRACKING_GIT_REF`.

The distribution's own files are covered by the GPLv3 license in the
[athenz-distribution repository](https://github.com/ctyano/athenz-distribution).
OCI images install this notice under `/usr/share/licenses/athenz-distribution`.
ZMS and ZTS carry the Athenz license in their application directories. The
other images install it under `/usr/share/licenses/athenz`. Linux packages
install their notices under `/usr/share/doc/<package>`.

Package license metadata covers the Athenz programs and any distribution
entrypoints included in the package. Bundled dependencies retain their own
license terms.

| Component | Where it is bundled | License and upstream source |
| --- | --- | --- |
| Smallstep CLI (`step`) | CLI image | Apache-2.0. The license shipped with the binary comes from the corresponding [Smallstep CLI release](https://github.com/smallstep/cli/releases). Read the version with `step version`. |
| BusyBox | Alpine-based CLI, DB, and UI images | GPL-2.0-only. Refer to the [BusyBox package recipe and patches](https://gitlab.alpinelinux.org/alpine/aports/-/commits/master/main/busybox) for the installed Alpine package version reported by `apk info -v busybox`. |
| MariaDB | DB image | GPL-2.0-only for the server. Refer to the [MariaDB package recipe and patches](https://gitlab.alpinelinux.org/alpine/aports/-/commits/master/main/mariadb) for the installed Alpine package version reported by `apk info -v mariadb`. |
| MySQL Connector/J | ZMS and ZTS images and Linux packages | GPL-2.0 with additional permissions including the Universal FOSS Exception. The JAR contains the license and exception. Find the source tag in the [MySQL Connector/J repository](https://github.com/mysql/mysql-connector-j/tags) using the version in `mysql-connector-j-<version>.jar`. |
| sharp-libvips | UI image | LGPL-3.0-or-later. The `@img/sharp-libvips-*` package README lists the bundled libraries and their licenses. Use the package version to find its build inputs in the [sharp-libvips release tags](https://github.com/lovell/sharp-libvips/tags). |

These references identify upstream code and recipes. A binary redistributor
must make the complete corresponding source for the exact distributed builds
available wherever the applicable license requires it.
