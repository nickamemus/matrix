extra:



matrix.technteach.net {

    encode gzip

    reverse_proxy synapse:8008

    header {
        Strict-Transport-Security "max-age=31536000;"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "DENY"
        Referrer-Policy "strict-origin-when-cross-origin"
    }
}



wsl.exe --user root --distribution Alpine passwd - WILL NOT WORK FOR CLOUD DEPLOY. NEED TO SET ROOT PASSWORD

su - 

touch deploy_matrix.sh




[PASTE CONTENTS OF PYTHON SCRIPT]

chmod +x deploy_matrix.sh


touch /opt/matrix/Caddyfile
touch /etc/caddy/CaddyFile.txt

./deploy_matrix.sh
  localhost:8008 \
  admin \
  'binglebong'


DNS Requirements

At your DNS provider:

Type	Name	Value
A	matrix	YOUR_SERVER_IP

Cloud VM Firewall

Open:

Port	Purpose
80	HTTP
443	HTTPS


on Alpine - change root password to use root otherwise you cant even sudo
vi /opt/matrix/data/homeserver.yaml - on script creation - sometimes username is garbled, stopping this container from starting. also adding "enable_registration: true
enable_registration_without_verification: true" to yaml file
vi /opt/matrix/caddy/Caddyfile - onm script creation - in this caddyfile, "tls on demand" must be changed to simply "reverse_proxy synapse:8008"
docker restart matrix-caddy
docker restart matrix-synapse
docker logs matrix-synapse

docker compose down /opt/matrix
docker-compose down -v - deletes docker config to reresh
rm -rf data
rm -rf postgres

docker exec -it matrix-synapse ss -tulpn - port bind check

curl http://localhost:8008/_matrix/client/versions

reconfig container: docker-compose run --rm synapse generate

wsl --unregister Alpine

wsl.exe --user root --distribution Alpine passwd

Internet
   ↓
Caddy (80/443)
   ↓
Synapse (8008 internal)
   ↓
PostgreSQL

TEST FROM INSIDE CONTAINER: docker exec matrix-synapse curl http://localhost:8008/_matrix/client/versions, docker exec matrix-synapse wget -qO- http://localhost:8008/_matrix/client/versions


Stop All 

docker stop $(sudo docker ps -aq) 

Remove All 

docker rm -f $(sudo docker ps -aq) 

Remove All Images 

docker rmi -f $(sudo docker images -aq) 

Remove Unused Networks 

sudo docker network prune -f 

Remove Unused Docker Volumes

sudo docker volume prune -a -f 











