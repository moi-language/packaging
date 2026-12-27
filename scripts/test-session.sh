#!/bin/bash
# Exercise the packaged VM in a private home with a local transport fixture.
set -eu
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export HOME="$work/home"
mkdir "$work/bin"
ln -s "$1/libexec" "$work/libexec"
ln -s "$1/bin/moil-dist" "$work/bin/moil-dist"
ln -s "$1/bin/moil" "$work/bin/moil"
sed "s|/usr/bin/curl|$work/transport|g" "$1/bin/mpkg" >"$work/bin/mpkg"
chmod +x "$work/bin/mpkg"
cat >"$work/transport" <<'MOCK'
#!/bin/bash
set -eu
token=$(printf '%064d' 1)
code=$(printf '%040d' 2)
[[ $* != *"$token"* && $* != *"$code"* && $* != *gho_* ]]
while (($#)); do
    case $1 in
        --output) out=$2; shift ;;
        --data-binary) input=${2#@}; shift ;;
        --url) url=$2; shift ;;
    esac
    shift
done
case $url in
    https://mpkg.aggitech.com/v1/github/device)
        [[ $(cat "$input") = start ]]
        if [[ -f $HOME/direct ]]; then printf github_http_525 >"$out"; printf 503; exit; fi
        printf '%s TEST-CODE 1 60' "$code" >"$out" ;;
    https://mpkg.aggitech.com/v1/github/client) printf app-example >"$out" ;;
    https://github.com/login/device/code) printf 'device_code=%s&user_code=TEST-CODE&interval=1&expires_in=60' "$code" >"$out" ;;
    https://github.com/login/oauth/access_token) printf 'access_token=gho_%036d&token_type=bearer&scope=' 3; exit ;;
    https://mpkg.aggitech.com/v1/github/session)
        [[ $(cat) = "Authorization: Bearer gho_$(printf '%036d' 3)" ]]
        printf '%s' "$token" >"$out" ;;
    https://mpkg.aggitech.com/v1/github/poll)
        [[ $(cat "$input") = "$code" ]]
        printf '%s' "$token" >"$out" ;;
    https://mpkg.aggitech.com/v1/github/whoami|https://mpkg.aggitech.com/v1/github/logout)
        [[ $(cat) = "Authorization: Bearer $token" ]]
        printf example-user >"$out" ;;
    *) exit 1 ;;
esac
printf 200
MOCK
chmod +x "$work/transport"
client="$work/bin/mpkg"
file="$HOME/.moilang/auth/official.session"
for mode in normal direct; do
    if "$client" whoami; then exit 1; fi
    if [[ $mode = direct ]]; then touch "$HOME/direct"; fi
    "$client" login
    chmod 644 "$file"
    [[ $("$client" whoami) = example-user ]]
    [[ $(ls -l "$file" | cut -c1-10) = -rw------- ]]
    "$client" logout
    [[ ! -e $file ]]
done
echo 'PASS packaged GitHub sessions'
