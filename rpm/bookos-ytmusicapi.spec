Name:           bookos-ytmusicapi
Version:        1.12.3
Release:        1%{?dist}
Summary:        YouTube Music client library for BookOS Player
License:        MIT
URL:            https://github.com/sigma67/ytmusicapi
BuildArch:      noarch
# The upstream wheel, downloaded and checksummed by check-packages.sh.
Source0:        ytmusicapi-%{version}-py3-none-any.whl
BuildRequires:  python3-devel
BuildRequires:  unzip
# Fedora 44 ships 1.10.2, whose search raises KeyError on the current YouTube
# Music layout; 1.11.0 fails too (checked 2026-12-24). It lives outside the
# Player package so that it can be updated alone when YouTube changes again.
Provides:       python3-ytmusicapi = %{version}
Obsoletes:      python3-ytmusicapi < %{version}

%description
Unofficial API for YouTube Music, used by BookOS Player to search and to sync
the library of the signed-in account.

%prep
%setup -q -c -T
unzip -q %{SOURCE0}

%install
install -d %{buildroot}%{python3_sitelib}
cp -a ytmusicapi ytmusicapi-%{version}.dist-info %{buildroot}%{python3_sitelib}/

%files
%license ytmusicapi-%{version}.dist-info/licenses/LICENSE
%{python3_sitelib}/ytmusicapi/
%{python3_sitelib}/ytmusicapi-%{version}.dist-info/
