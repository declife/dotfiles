#!/usr/bin/env -S guile --no-auto-compile -s
!#
;;; rofi で月カレンダーを表示する（日本の祝日・中国の祭日をマーク）
;;; 使い方: guile calendar.scm [年 月]
;;;   Alt+← / Alt+→ : 前月 / 翌月（月を選ぶ画面では前年 / 翌年）
;;;   Alt+↑ / Alt+↓ : 前年 / 翌年
;;;   Alt+t         : 今月に戻る
;;;   Alt+g         : 月を選ぶ画面 ⇔ カレンダーを切り替え
;;;   17 などと入力して Ctrl+Enter : その日を選ぶ
;;;     （Enter だと、絞り込んだ一覧でカーソルがある日が選ばれる。
;;;       rofi はカーソル位置を指定すると、絞り込み後もその位置を保つため）
;;;   2027-3 などと入力して Enter でも移動できる
;;;     （書き方: 2027-3 / 2027/03 / 2027年3月 / 202703 / 2027 / 3）
;;;   Enter         : 選んだ日付（と祝日名）を select-command に渡して終了
;;;
;;; rofi の script モードで動く。rofi は開いたままで、操作のたびに
;;; rofi がこのスクリプトを呼び直し、出力された内容で表示を入れ替える。
;;;   - 環境変数 ROFI_RETV がない → 自分で rofi を起動する（ランチャー）
;;;   - ROFI_RETV がある        → rofi から呼ばれた。1か月分の行を出力する
;;;   表示中の画面と年月は ROFI_DATA（"cal 2026 12" など）で rofi に覚えてもらう
;;; holidays.scm と同じフォルダに置き、calendar.rasi（見た目の設定）は ../themes/ に置いてください。
;;; 各日に旧暦（農暦）の日付も表示します。旧暦の月初めは月の名前（正月、闰六月など）を表示します。

(use-modules (srfi srfi-1) (ice-9 format) (ice-9 textual-ports) (ice-9 regex))

(define here (dirname (current-filename)))
(load (string-append here "/holidays.scm"))
(define rasi-file (string-append here "/../themes/calendar.rasi"))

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

(define (mesg y m evs)
  (let* ((start (days-from-civil y m 1))
         (end   (apply days-from-civil (append (next-month y m) '(1))))
         (in-month (filter (lambda (e) (and (>= (car e) start) (< (car e) end)))
                           (sort evs (lambda (a b) (< (car a) (car b))))))
         (lines (map (lambda (e)
                       (span (if (eq? (second e) 'jp) color-jp color-cn)
                             (format #f "● ~2d日(~a) ~a ~a"
                                     (third (civil-from-days (car e)))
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

;; "17" のように日の数字だけ入力されたら、その日を返す
;; （Ctrl+Enter か、どの行にも一致しない入力のときは、入力した文字そのものが戻ってくる）
(define (typed-day str start end)
  (let ((n (and (<= 1 (string-length str) 2) (string->number str))))
    (and n (exact-integer? n) (>= n 1) (<= (+ start n -1) end)
         (+ start n -1))))

;;; ---------- rofi とのやりとり ----------
;; 普段のテーマの上に calendar.rasi を重ねる
(define theme (format #f "@import \"~a\"" rasi-file))

;; rofi に渡す出力。最初の呼び出しだけ区切り文字を "|" にする設定を出す
;; （日付のマスが2行で "\n" を含むため）
(define (output opts rows)
  (when (equal? (getenv "ROFI_RETV") "0")
    (display "\0delim\x1f|\n"))
  (display (string-join
            (append (map (lambda (o) (string-append "\0" (car o) "\x1f" (cdr o))) opts)
                    rows)
            "|")))

(define (common-opts mode y m prompt mesg-text)
  (list (cons "prompt" prompt)
        (cons "message" mesg-text)
        (cons "markup-rows" "true")
        (cons "use-hot-keys" "true")        ; Alt+← などを有効にする
        (cons "data" (format #f "~a ~d ~d" mode y m))))

;;; ---------- カレンダー画面 ----------
;; カーソルを置く行（今月なら今日、ほかの月なら1日）。7 は曜日の見出しの分
(define (cal-sel y m)
  (let* ((start (days-from-civil y m 1))
         (end   (- (apply days-from-civil (append (next-month y m) '(1))) 1))
         (t     (today)))
    (+ 7 (weekday start) (- (if (and (>= t start) (<= t end)) t start) start))))

(define (show-cal y m)
  (let* ((evs   (events-for-year y))
         (start (days-from-civil y m 1))
         (grid-start (- start (weekday start)))   ; 日曜始まり
         (end   (- (apply days-from-civil (append (next-month y m) '(1))) 1))
         (header (map (lambda (n i)
                        (row (cond ((= i 0) (span color-jp n #t))
                                   ((= i 6) (span color-sat n #t))
                                   (else (string-append "<b>" n "</b>")))
                             #f))
                      weekday-names (iota 7)))
         (body (map (lambda (z)
                      (if (and (>= z start) (<= z end))
                          (row (day-cell z evs) #t (format #f "day ~d" z))
                          (row " \n " #f)))
                    (iota 42 grid-start)))
         (t (today))
         (in-month? (and (>= t start) (<= t end)))
         (sel (cal-sel y m)))
    (output (append (common-opts "cal" y m (format #f "~d年 ~d月" y m) (mesg y m evs))
                    (list (cons "new-selection" (number->string sel)))
                    (if in-month?
                        (list (cons "active" (number->string sel)))   ; 今日を強調
                        '()))
            (append header body))))

;;; ---------- 月を選ぶ画面（Alt+g） ----------
(define (show-pick y m)
  (output (append (common-opts "pick" y m (format #f "~d年" y)
                               (string-append
                                (span color-dim "月を選ぶか、年月を入力して Enter")
                                "\n"
                                (span color-dim "例: 2027-3 / 2027/03 / 2027年3月 / 202703 / 2027 / 3")
                                "\n" (span color-dim "Alt+←→ 年  Alt+g カレンダーに戻る")
                                "\n "))   ; 最後の行が欠けないように
                  (list (cons "new-selection" (number->string (- m 1)))
                        (cons "active" (number->string (- m 1)))))
          (map (lambda (i)
                 (row (format #f "<b>~d月</b>\n " i) #t (format #f "month ~d ~d" y i)))
               (iota 12 1))))

;;; ---------- 日付を選んだとき ----------
;; 何も出力しないで終わると rofi が閉じる
(define (select-day z)
  (let* ((names (map third (events-on z (events-for-year (first (civil-from-days z))))))
         (text  (format #f "~a~{ ~a~}" (fmt-date z "-") names)))
    ;; 出力を /dev/null に向ける（wl-copy は裏で残るので、rofi への出力をふさがないように）
    (system (format #f "printf '%s' '~a' | (~a) >/dev/null 2>&1" text select-command))))

;;; ---------- rofi から呼ばれたとき ----------
(define (handle retv)
  (let* ((data  (string-split (or (getenv "ROFI_DATA") "cal 0 0") #\space))
         (mode  (first data))
         (y     (string->number (second data)))
         (m     (string->number (third data)))
         (info  (string-split (or (getenv "ROFI_INFO") "") #\space))
         (arg   (let ((a (cdr (command-line)))) (if (pair? a) (car a) "")))
         (redraw (lambda (y m) (if (string=? mode "pick") (show-pick y m) (show-cal y m)))))
    (case retv
      ((0) (apply show-cal (start-ym)))
      ((1) (cond ((string=? (first info) "day")      ; 日付を選んだ
                  (select-day (string->number (second info))))
                 ((string=? (first info) "month")    ; 月を選んだ
                  (show-cal (string->number (second info)) (string->number (third info))))
                 (else (redraw y m))))
      ((2) (let ((start (days-from-civil y m 1))     ; 入力した文字（Ctrl+Enter か、どの行にも一致しないとき）
                 (end   (- (apply days-from-civil (append (next-month y m) '(1))) 1)))
             (cond ((and (string=? mode "cal") (typed-day arg start end)) => select-day)
                   ((parse-ym arg y m) => (lambda (ym) (apply show-cal ym)))
                   (else (redraw y m)))))
      ((10) (if (string=? mode "pick") (show-pick (- y 1) m) (apply show-cal (prev-month y m))))
      ((11) (if (string=? mode "pick") (show-pick (+ y 1) m) (apply show-cal (next-month y m))))
      ((12) (redraw (- y 1) m))
      ((13) (redraw (+ y 1) m))
      ((14) (let ((c (civil-from-days (today)))) (show-cal (first c) (second c))))
      ((15) (if (string=? mode "pick") (show-cal y m) (show-pick y m)))
      (else (redraw y m)))))

;;; ---------- 自分で rofi を起動する ----------
;; 最初に表示する年月（起動時の引数 → 環境変数 ROFI_CAL_START で受け渡す。なければ今月）
(define (start-ym)
  (let ((s (and=> (getenv "ROFI_CAL_START")
                  (lambda (s) (map string->number (string-split s #\space)))))
        (c (civil-from-days (today))))
    (if (and s (= (length s) 2) (every integer? s))
        s
        (list (first c) (second c)))))

(define (launch args)
  (let ((nums (filter-map string->number args)))
    (when (= (length nums) 2)
      (setenv "ROFI_CAL_START" (format #f "~d ~d" (first nums) (second nums)))))
  ;; guile をこの rofi で置き換える（guile のプロセスは残らない）
  (execlp "rofi" "rofi"
          "-show" "cal"
          "-modes" (format #f "cal:guile --no-auto-compile \"~a\"" (current-filename))
          "-theme-str" theme
          ;; 最初の画面だけは new-selection が効かないので、ここでカーソル位置を指定
          "-selected-row" (number->string (apply cal-sel (start-ym)))
          "-kb-custom-1" "Alt+Left"  "-kb-custom-2" "Alt+Right"
          "-kb-custom-3" "Alt+Up"    "-kb-custom-4" "Alt+Down"
          "-kb-custom-5" "Alt+t"     "-kb-custom-6" "Alt+g"))

;;; ---------- 開始 ----------
(let ((retv (getenv "ROFI_RETV")))
  (if retv
      (handle (string->number retv))
      (launch (cdr (command-line)))))
