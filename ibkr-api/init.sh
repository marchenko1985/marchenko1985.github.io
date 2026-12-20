#!/usr/bin/env bash

# Preparations:
# - java
# - client
# - certs


# Java (TODO: cross platform)

if ! [ -d java ]
then
    case "$(uname -s)" in
        Linux*)     JRE_OS=linux;;
        Darwin*)    JRE_OS=mac;;
        CYGWIN*)    JRE_OS=windows;;
        MINGW*)     JRE_OS=windows;;
        *)          echo "Unsupported platform"; exit 1;;
    esac
    # echo "JRE_OS: $JRE_OS"

    case "$(uname -m)" in
        x86_64)     JRE_ARCH=x64;;
        arm64)      JRE_ARCH=aarch64;;
        *)          echo "Unsupported architecture"; exit 1;;
    esac
    # echo "JRE_ARCH: $JRE_ARCH"

    # curl -s https://api.adoptopenjdk.net/v3/info/available_releases | jq -r ".most_recent_lts"
    JRE_LTS=$(curl -s https://api.adoptopenjdk.net/v3/info/available_releases | jq -r ".most_recent_lts")
    # echo "JRE_LTS: $JRE_LTS"

    # curl -s "https://api.adoptopenjdk.net/v3/assets/latest/$(curl -s https://api.adoptopenjdk.net/v3/info/available_releases | jq -r ".most_recent_lts")/hotspot"
    JRE_LINK=$(curl -s "https://api.adoptopenjdk.net/v3/assets/latest/$(curl -s https://api.adoptopenjdk.net/v3/info/available_releases | jq -r ".most_recent_lts")/hotspot" | jq -r ".[] | .binary | select(.os == \"$JRE_OS\" and .architecture == \"$JRE_ARCH\" and .image_type == \"jre\") | .package.link")
    # echo "JRE_LINK: $JRE_LINK"

    # if JRE_OS == "windows"
    # if [ "$JRE_OS" = "windows" ]
    # then
    #     JRE_LINK=$(echo $JRE_LINK | sed 's/https/http/')
    # else
    #     wget $JRE_LINK
    #     tar -xzf OpenJDK*.tar.gz
    #     mv jdk-*-jre java
    #     rm OpenJDK*.tar.gz
    # fi

    wget $JRE_LINK
    tar -xzf OpenJDK*.tar.gz
    mv jdk-*-jre java
    rm OpenJDK*.tar.gz
fi

# Client

if ! [ -d jars ]
then
    wget https://download2.interactivebrokers.com/portal/clientportal.gw.zip
    unzip clientportal.gw.zip
    rm clientportal.gw.zip
    # mkdir jars
    # cp build/lib/runtime/*.jar jars/
    # cp dist/*.jar jars/
    # rm -rf bin build dist doc root || true
fi

# Certs
# https://get.localhost.direct
# https://github.com/Upinel/localhost.direct
# wget -O certs.zip https://aka.re/localhost
# unzip -P localhost certs.zip
# rm certs.zip

# JKS (TODO: what is openssl and especially keytool are not installed?)
# openssl pkcs12 -export -in localhost.direct.crt -inkey localhost.direct.key -out keystore.p12 -name ib -passout pass:HelloWorldFromInteractiveBrokers2023
# keytool -importkeystore -srckeystore keystore.p12 -srcstoretype PKCS12 -destkeystore keystore.jks -deststoretype JKS -storepass HelloWorldFromInteractiveBrokers2023 -srcstorepass HelloWorldFromInteractiveBrokers2023
# rm localhost.direct.crt localhost.direct.key keystore.p12 || true


# Start
# TODO: JAVA_HOME depends on platform
# export JAVA_HOME=./java/Contents/Home
# java -server -cp "./:jars/*" ibgroup.web.core.clientportal.gw.GatewayStart --conf ./conf.yaml 

rm root/webapps/demo/index.html
ln -s "$PWD/index.html" "$PWD/root/webapps/demo/index.html"

