#!/bin/sh
set -eu

# Both targets use the same frozen package database; do not mix annual releases.
repo=https://ftp.math.utah.edu/pub/tex/historic/systems/texlive/2025/tlnet-final
installer_sha512=a307d7d11bcbd1f054ad0b0d476f7f12bc1a40d07445020edef8713b44453831d18a2f1722c3d2b0ea2e4fe6c06183a79d1c4049495113f412a9f5a570a8614d
case "${1:-}" in
    amd64) platform=x86_64-linux ;;
    arm64) platform=aarch64-linux ;;
    *) echo "Unsupported TeX Live architecture: ${1:-unset}" >&2; exit 1 ;;
esac
profile=$2
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
gpg_home="$work/gnupg"
mkdir -m 0700 "$gpg_home"
key_fpr=C78B82D8C79512F79CC0D7C80D5E5D9106BAB6BC
signing_fpr=D8F2F86057A857E42A88106A4CE1877E19438C70
db_sha512=2fb7adc54cff58fa55c5b7c1bd3034e1efd849d0b73535c8dcdf0d8a36f66998b7a578ae036ef24354641be5f3738b0ad1323b7318581d88a0e271d1ac12cb2b
fetch() {
    curl --fail --silent --show-error --location --retry 3 \
        --proto '=https' --proto-redir '=https' "$1" -o "$2"
}
fetch https://tug.org/texlive/files/texlive.asc texlive.asc
gpg --batch --no-options --homedir "$gpg_home" --import texlive.asc
primary_fprs=$(gpg --batch --no-options --homedir "$gpg_home" --with-colons --list-keys |
    awk -F: '$1=="pub"{primary=1;next} primary && $1=="fpr"{print $10;primary=0}')
test "$primary_fprs" = "$key_fpr"

for suffix in '' .sha512 .sha512.asc; do
    fetch "$repo/tlpkg/texlive.tlpdb$suffix" "texlive.tlpdb$suffix"
done
gpg --batch --no-options --homedir "$gpg_home" --status-fd 1 \
    --verify texlive.tlpdb.sha512.asc texlive.tlpdb.sha512 > repository-signature.status
awk -v signer="$signing_fpr" -v primary="$key_fpr" '
    $1=="[GNUPG:]" && $2=="GOODSIG"{good++}
    $1=="[GNUPG:]" && $2=="VALIDSIG" && $3==signer && $NF==primary{valid++}
    $1=="[GNUPG:]" && $2 ~ /^(EXPSIG|EXPKEYSIG|REVKEYSIG|KEYEXPIRED|SIGEXPIRED|BADSIG|ERRSIG|NO_PUBKEY)$/{bad++}
    END{exit !(good==1 && valid==1 && !bad)}
' repository-signature.status
test "$(awk 'NR==1{print $1}' texlive.tlpdb.sha512)" = "$db_sha512"
printf '%s  %s\n' "$db_sha512" texlive.tlpdb | sha512sum -c -
# The frozen installer and installed tlmgr both support this isolated keyring.
export TL_GNUPGHOME="$gpg_home"
export TL_GNUPG=gpg
export TL_GNUPGARGS='--batch --no-options --no-auto-key-retrieve'
run_verified() {
    if "$@" > texlive-command.log 2>&1; then
        cat texlive-command.log
    else
        cat texlive-command.log >&2
        return 1
    fi
    # TeX Live itself treats expired/revoked keys as non-fatal.
    if grep -Eiq 'not verified|expired.*key|key.*expired|revoked.*key|key.*revoked|gpg unavailable|no gpg available' texlive-command.log; then
        echo "TeX Live repository signature did not pass strict verification." >&2
        return 1
    fi
}
curl --fail --silent --show-error --location --retry 3 \
    --proto '=https' --proto-redir '=https' \
    "$repo/install-tl-unx.tar.gz" -o install-tl.tar.gz
printf '%s  %s\n' "$installer_sha512" install-tl.tar.gz | sha512sum -c -
mkdir installer
tar -xzf install-tl.tar.gz --strip-components=1 -C installer
{ cat "$profile"; printf '\nbinary_%s 1\n' "$platform"; } > install.profile
# Only the requested platform may be used; never copy amd64 binaries into arm64.
run_verified installer/install-tl -profile install.profile -repository "$repo" -verify-downloads
bin=/usr/local/texlive/2025/bin/$platform
run_verified "$bin/tlmgr" --repository "$repo" --verify-repo=all install esvect
install -d /opt/texlive
ln -s "$bin" /opt/texlive/bin
