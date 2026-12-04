#!/usr/bin/env -S guile --no-auto-compile -s
!#
;;; rofi で月カレンダーを表示する（日本の祝日・中国の祭日をマーク）
;;; 使い方: guile calendar.scm [年 月]
;;;
;;; 画面は2つあり、それぞれ別の rofi で開く。
;;;   カレンダー（calendar.rasi）: 文字の入力はしない。下には操作のヒントだけを出す
;;;     ← ↑ → ↓      : 日付の移動（rofi の標準の操作）
;;;     Alt+← / Alt+→ : 前月 / 翌月
;;;     Alt+↑ / Alt+↓ : 前年 / 翌年
;;;     Alt+t         : 今月に戻る
;;;     Alt+g         : 月を選ぶ画面を開く（カレンダーは閉じる）
;;;     Enter         : 選んだ日付（と祝日名）を select-command に渡して終了
;;;   月を選ぶ画面（calendar-pick.rasi）: 12か月を1列に並べる。下に入力欄がある
;;;     ↑ ↓           : 月の移動（rofi の標準の操作）
;;;     Alt+← / Alt+→ : 前月 / 翌月（年をまたぐと年も変わる）
;;;     Alt+↑ / Alt+↓ : 前年 / 翌年
;;;     Alt+t         : 今月のカレンダーを開く
;;;     Alt+g         : 元のカレンダーに戻る
;;;     Enter         : 選んだ月のカレンダーを開く
;;;     2027-3 などと入力して Enter でも、その月のカレンダーを開く
;;;       （書き方: 2027-3 / 2027/03 / 2027年3月 / 202703 / 2027 / 3）
;;;
;;; どちらも rofi の script モードで動く。rofi は開いたままで、操作のたびに
;;; rofi がこのスクリプトを呼び直し、出力された内容で表示を入れ替える。
;;;   - 環境変数 ROFI_RETV がない → 自分で rofi を起動する（ランチャー）
;;;   - ROFI_RETV がある        → rofi から呼ばれた。画面の中身を出力する
;;;   どちらの画面かは環境変数 CAL_SCREEN（"cal" / "pick"）、
;;;   表示中の年月は ROFI_DATA で rofi に覚えてもらう。
;;;   画面を切り替えるときは、もう一方の rofi を裏で起動し、今の rofi を閉じる。
;;; holidays.scm と同じフォルダに置き、calendar.rasi と calendar-pick.rasi（見た目の設定）は
;;; ../themes/ に置いてください。
;;; 各日に旧暦（農暦）の日付も表示します。旧暦の月初めは月の名前（正月、闰六月など）を表示します。

(use-modules (srfi srfi-1) (ice-9 format) (ice-9 textual-ports) (ice-9 regex))

(define here (dirname (current-filename)))
(load (string-append here "/holidays.scm"))
(define rasi-file (string-append here "/../themes/calendar.rasi"))
(define pick-rasi-file (string-append here "/../themes/calendar-pick.rasi"))

;; Enter で日付を選んだときに実行するコマンド（標準入力に「2026-02-17 春节」などを渡す）
(define select-command "wl-copy")

;;; ---------- 色（calendar.rasi の cal-jp などから読む） ----------
(define rasi-text
  (if (file-exists? rasi-file)
      (call-with-input-file rasi-file
        (lambda (p) (set-port-encoding! p "UTF-8") (get-string-all p)))
      ""))

(define (rasi-color name default)
  (let ((m (string-match (string-append name "[ \t]*:[ \t]*(#[0-9a-fA-F]+)") rasi-text)))
    (if m (match:substring m 1) default)))

(define color-jp  (rasi-color "cal-jp"  "#e06c75"))   ; 日本の祝日・日曜
(define color-cn  (rasi-color "cal-cn"  "#e5a000"))   ; 中国の祭日
(define color-sat (rasi-color "cal-sat" "#61afef"))   ; 土曜
(define color-dim (rasi-color "cal-dim" "#888888"))
(define color-lunar (rasi-color "cal-lunar" "#999999"))  ; 旧暦

;;; ---------- 祝祭日 ----------
;; 指定した年の祝祭日を ((日数 国 名前) ...) で返す
(define (events-for-year y)
  (append (map (lambda (h) (list (car h) 'jp (cdr h))) (japan-holidays y))
          (map (lambda (h) (list (car h) 'cn (cdr h))) (china-festivals y))))

(define (events-on z evs)
  (filter (lambda (e) (= (car e) z)) evs))

;;; ---------- 表示用の文字列 ----------
(define weekday-names '("日" "月" "火" "水" "木" "金" "土"))

(define (span color text . bold)
  (format #f "<span foreground='~a'>~a~a~a</span>"
          color (if (pair? bold) "<b>" "") text (if (pair? bold) "</b>" "")))

;; info は選ばれたときに環境変数 ROFI_INFO でスクリプトに戻ってくる
(define* (row text selectable? #:optional info)
  (cond ((not selectable?) (string-append text "\0nonselectable\x1ftrue"))
        (info (string-append text "\0info\x1f" info))
        (else text)))

(define (day-cell z evs)
  (let* ((d   (third (civil-from-days z)))
         (wd  (weekday z))
         (es  (events-on z evs))
         (jp? (any (lambda (e) (eq? (second e) 'jp)) es))
         (cn? (any (lambda (e) (eq? (second e) 'cn)) es))
         (num-color (cond (jp? color-jp) (cn? color-cn)
                          ((= wd 0) color-jp) ((= wd 6) color-sat) (else #f)))
         (num (if num-color
                  (span num-color (number->string d) (or jp? cn?))
                  (number->string d)))
         ;; 旧暦: 月初めは月の名前（太字）、それ以外は日（初二、十五 など）
         (lunar (let ((l (days->lunar z)))
                  (cond ((not l) "")
                        ((= (third l) 1)
                         (span color-lunar (lunar-month-name (second l) (fourth l)) #t))
                        (else (span color-lunar (lunar-day-name (third l)))))))
         (label (string-join
                 (map (lambda (e)
                        (span (if (eq? (second e) 'jp) color-jp color-cn) (third e)))
                      es)
                 "・")))
    (string-append num " <small>" lunar "</small>"
                   "\n<small>" (if (string-null? label) " " label) "</small>")))

;; 1桁の日の前に数字1文字分の空白（U+2007 FIGURE SPACE）を入れて、2桁の日と桁をそろえる
;; （普通の空白は数字より幅が狭いフォントが多く、ずれるため）
(define (pad-day d)
  (if (< d 10)
      (string-append (string (integer->char #x2007)) (number->string d))
      (number->string d)))

(define (mesg y m evs)
  (let* ((start (days-from-civil y m 1))
         (end   (apply days-from-civil (append (next-month y m) '(1))))
         (in-month (filter (lambda (e) (and (>= (car e) start) (< (car e) end)))
                           (sort evs (lambda (a b) (< (car a) (car b))))))
         (lines (map (lambda (e)
                       (span (if (eq? (second e) 'jp) color-jp color-cn)
                             (format #f "● ~a日(~a) ~a ~a"
                                     (pad-day (third (civil-from-days (car e))))
                                     (list-ref weekday-names (weekday (car e)))
                                     (if (eq? (second e) 'jp) "🇯🇵" "🇨🇳")
                                     (third e))))
                     in-month)))
    (string-append
     (if (null? lines) (span color-dim "今月の祝祭日はありません")
         (string-join lines "\n"))
     "\n ")))   ; 最後の空行: CJK フォントで行の高さがずれて最終行が欠けるのを防ぐ

;;; ---------- 月の計算 ----------
(define (next-month y m) (if (= m 12) (list (+ y 1) 1) (list y (+ m 1))))
(define (prev-month y m) (if (= m 1)  (list (- y 1) 12) (list y (- m 1))))

(define (today)
  (let ((t (localtime (current-time))))
    (days-from-civil (+ 1900 (tm:year t)) (+ 1 (tm:mon t)) (tm:mday t))))

;;; ---------- 年月の入力を読む ----------
;; "2027-3" "2027/03" "2027年3月" "202703" → (2027 3)
;; "2027" → その年の同じ月、"3" → 表示中の年の3月。読めなければ #f
(define (parse-ym str y0 m0)
  (let* ((s (string-map (lambda (c) (if (memv c '(#\年 #\/ #\. #\space #\　)) #\- c))
                        (string-delete #\月 (string-trim-both str))))
         (parts (filter (lambda (p) (not (string-null? p))) (string-split s #\-)))
         (nums (map string->number parts))
         (ym (and (pair? nums)
                  (every (lambda (n) (and n (exact-integer? n) (>= n 0))) nums)
                  (case (length nums)
                    ((2) nums)
                    ((1) (let ((n (car nums)) (len (string-length (car parts))))
                           (cond ((= len 6) (list (quotient n 100) (remainder n 100)))
                                 ((= len 4) (list n m0))
                                 ((<= len 2) (list y0 n))
                                 (else #f))))
                    (else #f)))))
    (and ym
         (<= 1901 (first ym) 2099)
         (<= 1 (second ym) 12)
         ym)))

;;; ---------- rofi とのやりとり ----------
;; rofi に渡す出力。最初の呼び出しだけ区切り文字を "|" にする設定を出す
;; （日付のマスが2行で "\n" を含むため）
(define (output opts rows)
  (when (equal? (getenv "ROFI_RETV") "0")
    (display "\0delim\x1f|\n"))
  (display (string-join
            (append (map (lambda (o) (string-append "\0" (car o) "\x1f" (cdr o))) opts)
                    rows)
            "|")))

(define (common-opts prompt mesg-text data)
  (list (cons "prompt" prompt)
        (cons "message" mesg-text)
        (cons "markup-rows" "true")
        (cons "use-hot-keys" "true")        ; Alt+← などを有効にする
        ;; new-selection（カーソル位置の指定）を有効にする。rofi 2.x では、これがないと
        ;; 画面を入れ替えるたびにカーソルが先頭の行に戻る。
        ;; rofi 2.x はこの値を「次の操作」のときに使うので、毎回出しておく
        (cons "keep-selection" "true")
        (cons "data" data)))

;;; ---------- カレンダー画面 ----------
;; カーソルを置く行（今月なら今日、ほかの月なら1日）
;; 1行目の日曜から数えた位置（曜日の見出しは calendar.rasi 側にあり、行には含まない）
(define (cal-sel y m)
  (let* ((start (days-from-civil y m 1))
         (end   (- (apply days-from-civil (append (next-month y m) '(1))) 1))
         (t     (today)))
    (+ (weekday start) (- (if (and (>= t start) (<= t end)) t start) start))))

(define (show-cal y m)
  (let* ((evs   (events-for-year y))
         (start (days-from-civil y m 1))
         (grid-start (- start (weekday start)))   ; 日曜始まり
         (end   (- (apply days-from-civil (append (next-month y m) '(1))) 1))
         ;; 1日の前は曜日をそろえるための空のマス（選べない）。
         ;; 月末の後ろも、最後の週の土曜日まで空のマスで埋める（それより後の週は作らない）
         (cells (* 7 (quotient (+ (- end grid-start) 1 6) 7)))
         (body (map (lambda (z)
                      (if (or (< z start) (> z end))
                          (row " \n " #f)
                          (row (day-cell z evs) #t (format #f "day ~d" z))))
                    (iota cells grid-start)))
         (t (today))
         (in-month? (and (>= t start) (<= t end)))
         (sel (cal-sel y m)))
    (output (append (common-opts (format #f "~d年 ~d月" y m) (mesg y m evs) (format #f "~d ~d" y m))
                    (list (cons "new-selection" (number->string sel)))
                    (if in-month?
                        (list (cons "active" (number->string sel)))   ; 今日を強調
                        '()))
            body)))

;;; ---------- 月を選ぶ画面 ----------
;; y 年の 12 か月を1列に並べる。cy cm は Alt+g で戻るカレンダーの年月
(define (show-pick y m cy cm)
  (output (append (common-opts (format #f "~d年" y)
                               (string-append
                                (span color-dim "年月を入力して Enter でも開ける")
                                "\n"
                                (span color-dim "例: 2027-3 / 2027年3月 / 202703")
                                "\n ")   ; 最後の行が欠けないように
                               (format #f "~d ~d ~d ~d" y m cy cm))
                  (list (cons "new-selection" (number->string (- m 1))))   ; カーソルを m 月に
                  ;; 強調（active）は、カレンダーの「今日」と同じく「今月」に付ける
                  (let ((c (civil-from-days (today))))
                    (if (= y (first c))
                        (list (cons "active" (number->string (- (second c) 1))))
                        '())))
          (map (lambda (i)
                 (row (format #f "<b>~d月</b>" i) #t (format #f "month ~d ~d" y i)))
               (iota 12 1))))

;;; ---------- 日付を選んだとき ----------
;; 何も出力しないで終わると rofi が閉じる
(define (select-day z)
  (let* ((names (map third (events-on z (events-for-year (first (civil-from-days z))))))
         (text  (format #f "~a~{ ~a~}" (fmt-date z "-") names)))
    ;; 出力を /dev/null に向ける（wl-copy は裏で残るので、rofi への出力をふさがないように）
    (system (format #f "printf '%s' '~a' | (~a) >/dev/null 2>&1" text select-command))))

;;; ---------- 画面の切り替え ----------
;; もう一方の画面の rofi を裏で起動して、今の rofi は閉じる（何も出力しないで終わると閉じる）。
;; 新しい rofi は、今の rofi が終わるのを待ってから開く（最長 2 秒）。
;; 先に開くと、キーボードの取り合いになって開けないことがあるため。
;; 今の rofi の PID は、起動時に CAL_ROFI_PID に入れてある
;; （rofi はこのスクリプトを孫プロセスとして起動するので、getppid では rofi にならない）
(define (switch-to . args)
;; ROFI_RETV などは消しておく（残っていると、新しい guile が「rofi から呼ばれた」と思ってしまう）
  (system (format #f "(i=0; while kill -0 ~a 2>/dev/null && [ $i -lt 100 ]; do sleep 0.02; i=$((i+1)); done; exec env -u ROFI_RETV -u ROFI_DATA -u ROFI_INFO guile --no-auto-compile '~a'~{ ~a~}) </dev/null >/dev/null 2>&1 &"
                  (or (getenv "CAL_ROFI_PID") "0") (current-filename) args)))

(define (open-cal y m)          (switch-to y m))
(define (open-pick y m cy cm)   (switch-to "--pick" y m cy cm))

;;; ---------- rofi から呼ばれたとき ----------
(define (getenv-nums name)
  (map string->number (string-split (or (getenv name) "") #\space)))

(define (handle-cal retv)
  (let* ((ym   (if (= retv 0) (start-nums) (getenv-nums "ROFI_DATA")))
         (y    (first ym))
         (m    (second ym))
         (info (string-split (or (getenv "ROFI_INFO") "") #\space)))
    (case retv
      ((0)  (show-cal y m))
      ((1)  (if (string=? (first info) "day")           ; 日付を選んだ
                (select-day (string->number (second info)))
                (show-cal y m)))
      ((10) (apply show-cal (prev-month y m)))           ; Alt+← 前月
      ((11) (apply show-cal (next-month y m)))           ; Alt+→ 翌月
      ((12) (show-cal (- y 1) m))                        ; Alt+↑ 前年
      ((13) (show-cal (+ y 1) m))                        ; Alt+↓ 翌年
      ((14) (let ((c (civil-from-days (today)))) (show-cal (first c) (second c))))
      ((15) (open-pick y m y m))                         ; Alt+g 月を選ぶ画面へ
      (else (show-cal y m)))))

(define (handle-pick retv)
  (let* ((d    (if (= retv 0) (start-nums) (getenv-nums "ROFI_DATA")))
         (y    (first d))  (m  (second d))               ; 表示中の年と、カーソルを置いた月
         (cy   (third d))  (cm (fourth d))               ; Alt+g で戻るカレンダーの年月
         (info (string-split (or (getenv "ROFI_INFO") "") #\space))
         ;; Alt キーで動かすときの基準はカーソルのある月（Alt キーでも ROFI_INFO が渡ってくる）
         (cur  (if (string=? (first info) "month")
                   (list (string->number (second info)) (string->number (third info)))
                   (list y m)))
         (arg  (let ((a (cdr (command-line)))) (if (pair? a) (car a) "")))
         (pick (lambda (ym) (show-pick (first ym) (second ym) cy cm))))
    (case retv
      ((0)  (show-pick y m cy cm))
      ((1)  (apply open-cal cur))                        ; 月を選んだ → その月のカレンダー
      ((2)  (let ((ym (parse-ym arg y m)))               ; 入力した年月（どの行にも一致しないとき）
              (if ym (apply open-cal ym) (show-pick y m cy cm))))
      ((10) (pick (apply prev-month cur)))               ; Alt+← 前月
      ((11) (pick (apply next-month cur)))               ; Alt+→ 翌月
      ((12) (pick (list (- (first cur) 1) (second cur)))) ; Alt+↑ 前年
      ((13) (pick (list (+ (first cur) 1) (second cur)))) ; Alt+↓ 翌年
      ((14) (let ((c (civil-from-days (today)))) (open-cal (first c) (second c))))
      ((15) (open-cal cy cm))                            ; Alt+g 元のカレンダーに戻る
      (else (show-pick y m cy cm)))))

;;; ---------- 自分で rofi を起動する ----------
;; 起動時の年月などは環境変数 CAL_START で rofi に（その先のスクリプトに）受け渡す
(define (start-nums)
  (let ((n (getenv-nums "CAL_START"))
        (c (civil-from-days (today))))
    (if (and (>= (length n) 2) (every integer? n))
        n
        (list (first c) (second c) (first c) (second c)))))

(define (launch args)
  (let* ((pick? (and (pair? args) (string=? (car args) "--pick")))
         (nums  (filter-map string->number (if pick? (cdr args) args)))
         (c     (civil-from-days (today)))
         (ym    (if (>= (length nums) 2) (list (first nums) (second nums))
                    (list (first c) (second c))))
         (start (if pick?
                    (append ym (if (= (length nums) 4) (cddr nums) ym))   ; 戻り先の年月
                    ym)))
    (setenv "CAL_SCREEN" (if pick? "pick" "cal"))
    (setenv "CAL_START" (string-join (map number->string start) " "))
    ;; execlp で guile がそのまま rofi に置き換わるので、今の PID がそのまま rofi の PID になる
    (setenv "CAL_ROFI_PID" (number->string (getpid)))
    ;; guile をこの rofi で置き換える（guile のプロセスは残らない）
    (execlp "rofi" "rofi"
            "-show" "cal"
            "-modes" (format #f "cal:guile --no-auto-compile \"~a\"" (current-filename))
            "-theme-str" (format #f "@import \"~a\"" (if pick? pick-rasi-file rasi-file))
            ;; 最初の画面だけは new-selection が効かないので、ここでカーソル位置を指定
            "-selected-row" (number->string (if pick? (- (second ym) 1) (apply cal-sel ym)))
            "-kb-custom-1" "Alt+Left"  "-kb-custom-2" "Alt+Right"
            "-kb-custom-3" "Alt+Up"    "-kb-custom-4" "Alt+Down"
            "-kb-custom-5" "Alt+t"     "-kb-custom-6" "Alt+g")))

;;; ---------- 開始 ----------
(let ((retv (getenv "ROFI_RETV")))
  (cond ((not retv) (launch (cdr (command-line))))
        ((equal? (getenv "CAL_SCREEN") "pick") (handle-pick (string->number retv)))
        (else (handle-cal (string->number retv)))))
