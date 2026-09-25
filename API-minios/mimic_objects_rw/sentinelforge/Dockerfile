# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

FROM ubuntu:22.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y curl git python3 python3-pip golang-go jq
WORKDIR /app
COPY . .
RUN chmod +x main.sh build.sh
ENTRYPOINT ["./main.sh"]

# /*
# * End Copyright © Devin B. Royal. All Rights Reserved.
# */
