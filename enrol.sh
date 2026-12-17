#!/usr/bin/env sh
docker compose exec op bin/console beffroi:user:enrolment-ticket admin

if [ ! -e beffroi-tui ]; then
  wget -O beffroi-tui https://github.com/beffroi-auth/beffroi/releases/download/0.1.1/beffroi-tui-linux-x86_64
  chmod a+x beffroi-tui
fi

docker compose exec op bin/console beffroi:client:token:issue tui --administration

./beffroi-tui register https://op.localhost https://admin.op.localhost
