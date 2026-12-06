# Experimental Android 5.0 build host.
# This is a pinned-era starting point, not yet validated by a successful AOSP build.
FROM ubuntu:14.04

ENV DEBIAN_FRONTEND=noninteractive
RUN sed -i \
    -e 's|http://archive.ubuntu.com/ubuntu|https://old-releases.ubuntu.com/ubuntu|g' \
    -e 's|http://security.ubuntu.com/ubuntu|https://old-releases.ubuntu.com/ubuntu|g' \
    /etc/apt/sources.list \
 && apt-get -o Acquire::Check-Valid-Until=false update \
 && apt-get install -y --no-install-recommends \
    openjdk-7-jdk \
    python \
    git-core gnupg flex bison gperf \
    build-essential make gcc-multilib g++-multilib \
    libc6-dev-i386 lib32ncurses5-dev lib32z1-dev \
    zlib1g-dev libxml2-utils xsltproc unzip zip curl \
    x11proto-core-dev libx11-dev libgl1-mesa-dev \
    ca-certificates file bc \
 && rm -rf /var/lib/apt/lists/*

ENV JAVA_HOME=/usr/lib/jvm/java-7-openjdk-amd64
ENV PATH=${JAVA_HOME}/bin:${PATH}
WORKDIR /work

# Build from a mounted source tree; never bake the user's repository into this image.
CMD ["/bin/bash"]
