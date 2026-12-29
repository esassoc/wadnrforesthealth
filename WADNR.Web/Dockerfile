FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS base
WORKDIR /app
EXPOSE 8080
EXPOSE 8081

FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src

SHELL ["/bin/bash", "-o", "pipefail", "-c"]
COPY WADNR.Web/.nvmrc                        ./WADNR.Web/.nvmrc
RUN NODE_VERSION=$(cat WADNR.Web/.nvmrc) \
    && echo "Installing Node Version: ${NODE_VERSION}" \
    && curl -SL "https://nodejs.org/dist/${NODE_VERSION}/node-${NODE_VERSION}-linux-x64.tar.gz" --output nodejs.tar.gz \
    && curl -SL "https://nodejs.org/dist/${NODE_VERSION}/SHASUMS256.txt" --output SHASUMS256.txt \
    && grep "linux-x64.tar.gz" SHASUMS256.txt > sha-sum.txt \
    && NODE_DOWNLOAD_SHA=$(awk '{print $1}' sha-sum.txt) \
    && echo "${NODE_DOWNLOAD_SHA} nodejs.tar.gz" | sha256sum -c - \
    && tar -xzf "nodejs.tar.gz" -C /usr/local --strip-components=1 \
    && rm nodejs.tar.gz SHASUMS256.txt sha-sum.txt \
    && ln -s /usr/local/bin/node /usr/local/bin/nodejs
    
COPY WADNR.Web/                        ./WADNR.Web

RUN dotnet restore WADNR.Web/WADNR.Web.csproj

RUN dotnet build ./WADNR.Web/WADNR.Web.csproj -c Release -o /app
WORKDIR /src/WADNR.Web/

RUN npm cache clean --force
RUN npm uninstall   -g angular-cli
RUN npm install     -g @angular/cli@22.3.2
RUN npm install

# HTML from the database or a user must go through DOMPurify before Angular's sanitizer is bypassed:
# fail the build on any bypassSecurityTrust* outside src/app/shared/helpers/sanitize-html.ts, and run
# the unit tests that pin what the sanitizer keeps and strips.
RUN npm run lint:sanitizer
RUN npm run test:ci

ARG env
# The image tag, so browser logs in Datadog carry the same version as the pod's. Empty outside the pipeline.
ARG version=
RUN npm run build-${env} -- --define "WADNR_BUILD_VERSION='${version}'"

FROM build AS publish
RUN dotnet publish WADNR.Web.csproj -c Release -o /app

FROM base AS final
WORKDIR /app
COPY --from=publish /app .
ENTRYPOINT ["dotnet", "WADNR.Web.dll"]
