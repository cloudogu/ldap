ARG DOGU_BASE_IMAGE=registry.cloudogu.com/official/base:3.24.1-3
ARG ALPINE_BASE_IMAGE=alpine:3.24@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf
ARG OPENLDAP_PKG_VER=2.6.15-r0

FROM scratch AS ldap-resources
COPY ./resources /
COPY ./dogu.json /dogu.json

FROM ${DOGU_BASE_IMAGE} AS dogu-base

FROM ${ALPINE_BASE_IMAGE} AS ldap-common
ARG OPENLDAP_PKG_VER

RUN set -eux -o pipefail \
    && addgroup -g 101 -S ldap \
    && adduser -u 100 -S -G ldap -h /var/lib/openldap ldap \
    && apk update \
    && apk upgrade \
    && apk add --update openldap=${OPENLDAP_PKG_VER} openldap-clients openldap-back-mdb \
                     openldap-overlay-memberof openldap-overlay-refint openldap-overlay-unique \
                     openldap-overlay-ppolicy \
                     openldap-overlay-sssvlv \
                     ca-certificates jq openssl tar zip unzip mailx ssmtp \
                     supercronic \
                     bash \
                     su-exec \
    && rm -rf /var/cache/apk/*

EXPOSE 389

COPY --from=ldap-resources / /
COPY --from=dogu-base /usr/local/bin/doguctl /usr/local/bin/doguctl
RUN set -eux -o pipefail \
    && chmod 0755 /startup.sh /usr/local/bin/doguctl /component/init-persistence-layout.sh /component/reconcile-service-accounts.sh \
    && chown -R 100:101 /srv/openldap/ldif.d \
    && chmod -R ug+rwX /srv/openldap/ldif.d

FROM ldap-common AS dogu

LABEL NAME="official/ldap" \
      VERSION="2.6.15-4" \
      maintainer="hello@cloudogu.com"

RUN set -eux -o pipefail \
    && chmod 0755 /srv/openldap/create-sa.sh

HEALTHCHECK CMD doguctl healthy ldap || exit 1

# FIRE IT UP
CMD ["/startup.sh"]
