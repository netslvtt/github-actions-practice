set -euo pipefail
docker run -d --name nexus -p 127.0.0.1:8081:8081 sonatype/nexus3:3.70.1
base=http://127.0.0.1:8081
for i in {1..100}; do
  if curl -fs "$base/service/rest/v1/status"; then break; fi
  sleep 3
done
pass=$(docker exec nexus cat /nexus-data/admin.password)
echo "::add-mask::$pass"
gpg --batch --pinentry-mode loopback --passphrase '' --quick-generate-key 'Lab <lab@example.org>' rsa2048 sign 1d
gpg --armor --export-secret-keys lab@example.org | jq -Rs '{name:"syspulse",online:true,storage:{blobStoreName:"default",strictContentTypeValidation:true,writePolicy:"ALLOW"},apt:{distribution:"stable"},aptSigning:{keypair:.,passphrase:""}}' > "$RUNNER_TEMP/repo.json"
curl -fsS -u "admin:$pass" -H 'Content-Type: application/json' --data-binary "@$RUNNER_TEMP/repo.json" "$base/service/rest/v1/repositories/apt/hosted"
gpg --export lab@example.org > "$RUNNER_TEMP/lab.gpg"
for deb in syspulse_*.deb dist/*.deb; do
  echo "Publishing $deb"
  dpkg -I "$deb"
  curl --fail-with-body -sS -u "admin:$pass" -H 'Content-Type: application/octet-stream' --data-binary "@$deb" "$base/repository/syspulse/"
  dpkg-deb --fsys-tarfile "$deb" | tar -xO ./usr/bin/syspulse | sha256sum > "$RUNNER_TEMP/hash"
  docker run --rm --network host -i -v "$RUNNER_TEMP/lab.gpg:/etc/apt/keyrings/lab.gpg:ro" -e EXPECT="$(cut -d' ' -f1 "$RUNNER_TEMP/hash")" -e VER -e PASS="$pass" ubuntu:22.04 bash -eu <<'CHECK'
echo "machine http://127.0.0.1:8081 login admin password $PASS" >/etc/apt/auth.conf
chmod 600 /etc/apt/auth.conf
echo 'deb [signed-by=/etc/apt/keyrings/lab.gpg] http://127.0.0.1:8081/repository/syspulse/ stable main' >/etc/apt/sources.list
for i in {1..8}; do
  if apt-get update -o APT::Update::Error-Mode=any && apt-get install -y "syspulse=$VER"; then break; fi
  sleep 4
done
apt-cache policy syspulse
echo "$EXPECT  /usr/bin/syspulse" | sha256sum -c -
syspulse --version
test "$(syspulse --version)" = "syspulse $VER"
CHECK
done


