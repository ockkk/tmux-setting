# tmux dotfiles bootstrap

이 디렉터리는 새 macOS 로컬에서 tmux/Ghostty 환경을 한 번에 맞추기 위한 템플릿입니다.

## 포함 파일

- `.tmux.conf`: 현재 로컬 기준 tmux 설정
- `bootstrap.sh`: tmux 설치, im-select 설치, tmux 플러그인 설치, `~/.tmux.conf` 링크, Ghostty 키바인드 보정

## 실행

```bash
cd dotfiles
./bootstrap.sh
```

원격에서 한 줄 실행을 원하면 아래 중 하나로 사용하면 됩니다.

```bash
# bootstrap.sh를 저장소 루트에 둘 때
curl -fsSL https://raw.githubusercontent.com/<your-id>/dotfiles/main/bootstrap.sh | bash

# 현재처럼 dotfiles/ 하위에 둘 때
curl -fsSL https://raw.githubusercontent.com/<your-id>/<repo>/main/dotfiles/bootstrap.sh | bash
```

## 적용 후 확인

```bash
tmux show -g prefix
tmux show -g extended-keys
tmux show -g terminal-features
```

Ghostty에서 `Cmd+Shift+,`로 config reload 후 `Cmd+a`/`Shift+Enter`를 확인하세요.
