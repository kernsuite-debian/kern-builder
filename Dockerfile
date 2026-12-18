# Clean KERN build environment. One image per Ubuntu series:
#   docker build --build-arg DIST=noble    --build-arg PPA=kern-10 -t kern-builder:noble    .
#   docker build --build-arg DIST=resolute --build-arg PPA=        -t kern-builder:resolute .
ARG DIST=noble
FROM ubuntu:${DIST}
ARG PPA=kern-10
ENV DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8

RUN echo 'Acquire::Retries "5";' > /etc/apt/apt.conf.d/80retries \
 && sed -i 's/^Components: main.*/Components: main restricted universe multiverse/' \
        /etc/apt/sources.list.d/ubuntu.sources \
 && apt-get update \
 && apt-get install -y --no-install-recommends \
        build-essential devscripts equivs lintian fakeroot dpkg-dev \
        software-properties-common gpg-agent ca-certificates quilt \
 && if [ -n "$PPA" ]; then add-apt-repository -y ppa:kernsuite/$PPA; fi \
 && apt-get purge -y --auto-remove software-properties-common \
 && apt-get update \
 && rm -rf /var/lib/apt/lists/*

# software-properties-common (needed only for add-apt-repository) drags in
# python3-setuptools, which hid missing build-deps that Launchpad's minimal
# chroot does not have (meqtrees-cattery 1.8.0-3kern1 FTBFS). Purged above.
COPY build-in-container.sh /usr/local/bin/build-in-container
RUN chmod +x /usr/local/bin/build-in-container
