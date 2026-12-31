export const environment = {
    production: false,
    staging: true,
    dev: false,
    mainAppApiUrl: "https://wadnr.qa.esassoc.dev/internal-api",
    geoserverMapServiceUrl: "https://geoserver-wadnr.qa.esassoc.dev/geoserver/WADNRForestHealth",
    datadog: {
        clientToken: "pub6bc5bcb39be6b4c926271a35cb8cb46a",
        site: "datadoghq.com",
        service: "wadnr-angular",
        env: "qa",
    },
    auth0: {
        domain: "wadnr-qa.us.auth0.com",
        clientId: "QioXm2t3RjItBMOqcFgWOqbRoYzK1gk7",
        audience: "WADNRAPI",
    },
};
