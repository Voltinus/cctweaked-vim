# CC: Tweaked Vim

Modularny edytor w stylu Vima dla komputerów CC: Tweaked. Obecny etap
obejmuje podstawy MVP. Plan dalszych prac znajduje się w `todo.txt`.

## Uruchamianie

Umieść pliki `main.lua`, `buffer.lua`, `state.lua`, `motions.lua`,
`commands.lua` i `render.lua` w jednym katalogu w komputerze CC.
Uruchom `main plik.lua` lub `main` dla bufora bez nazwy.

Opcjonalnie zbuduj pojedynczy plik na komputerze z Node.js poleceniem
`node build.js`. Wynikiem jest `ccvim.lua`, który można skopiować do gry
i uruchomić przez `ccvim plik.lua`. Inna ścieżka wyjściowa jest opcjonalnym
argumentem skryptu.

## Sterowanie

- NORMAL — `h j k l`, strzałki, `w b e`, `0 ^ $`, `gg G`. Ruchy
  przyjmują licznik, np. `3j` lub `12G`.
- `i` wstawia przed kursorem, `a` po nim. Z INSERT wraca Ctrl+[,
  szybkie `jj` lub `jk`, albo kliknięcie paska stanu. Samo `j` jest
  wstawiane po krótkim opóźnieniu. Dostępność Ctrl+[ zależy od klienta.
- `:` otwiera polecenia. Enter zatwierdza, Ctrl+[ anuluje.
- `:w` zapisuje, `:w plik` zapisuje pod nazwą, `:q` zamyka czysty bufor,
  `:q!` porzuca zmiany, `:wq` zapisuje i zamyka, `:x` zapisuje zmiany
  i zamyka. Błąd zapisu pozostawia edytor otwarty.

## Zakres i ograniczenia

Tekst jest przechowywany jako linie i indeksowany bajtowo. Zakończenia CRLF
są normalizowane do LF. Tabulator jest wyświetlany jako jedna spacja,
a klawisz Tab wstawia cztery spacje. Edytor nie ma jeszcze Visual, operatorów,
undo/redo, wyszukiwania ani integracji peryferiów. Zapis używa `fs.open`
w trybie `w`, więc awaria podczas zapisu może pozostawić niepełny plik.
Przerwanie Ctrl+T kończy sesję i może spowodować utratę zmian.

## Testy

Z katalogu projektu uruchom `lua test.lua` w środowisku Lua 5.2+.
Testy sprawdzają logikę bufora, ruchy, widok i polecenia z atrapą API fs.
W grze należy sprawdzić klawiaturę, pasek stanu, schowek, zapis oraz mały
ekran Pocket Computer. Moduły są obecnie ładowane przez `dofile`.

Inspiracje — Walcriz/cctweaked-vi oraz edit.lua z CC: Tweaked.
