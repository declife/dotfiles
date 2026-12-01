#!/usr/bin/env -S guile --no-auto-compile -s
!#
;;; rofi で月カレンダーを表示する（日本の祝日・中国の祭日をマーク）
;;; 使い方: guile calendar.scm [年 月]
;;;   Alt+← / Alt+→ : 前月 / 翌月
;;;   Alt+↑ / Alt+↓ : 前年 / 翌年
;;;   Alt+t         : 今月に戻る
;;;   Alt+g         : 年月を入力して移動
;;;   17 などと入力して Enter : その日を出力
;;;   2027-3 などと入力して Enter でも移動できる
;;;     （書き方: 2027-3 / 2027/03 / 2027年3月 / 202703 / 2027 / 3）
;;;   Enter         : 選んだ日付（と祝日名）を標準出力に出して終了
;;; holidays.scm と同じフォルダに置き、calendar.rasi（見た目の設定）は ../themes/ に置いてください。
;;; 各日に旧暦（農暦）の日付も表示します。旧暦の月初めは月の名前（正月、闰六月など）を表示します。

(use-modules (srfi srfi-1) (ice-9 format) (ice-9 popen) (ice-9 textual-ports) (ice-9 regex))

(define here (dirname (current-filename)))
(load (string-append here "/holidays.scm"))
(define rasi-file (string-append here "/../themes/calendar.rasi"))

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

(define (row text selectable?)
  (if selectable? text (string-append text "\0nonselectable\x1ftrue")))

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
;; （rofi は -selected-row を使うと絞り込み後のカーソル位置がずれるため自前で処理）
(define (typed-day str start end)
  (let ((n (and (<= 1 (string-length str) 2) (string->number str))))
    (and n (exact-integer? n) (>= n 1) (<= (+ start n -1) end)
         (+ start n -1))))

;;; ---------- rofi 呼び出し ----------
;; 普段のテーマの上に calendar.rasi を重ねる
(define theme (format #f "@import \"~a\"" rasi-file))

(define (run-rofi items args)
  (call-with-values
      (lambda () (pipeline (list (cons "rofi" args))))
    (lambda (from to pids)
      (set-port-encoding! to "UTF-8")
      (set-port-encoding! from "UTF-8")
      (display (string-join items "|") to)
      (close-port to)
      (let ((out (string-trim-both (get-string-all from))))
        (close-port from)
        (values (status:exit-val (cdr (waitpid (car pids)))) out)))))

;;; ---------- 移動先を聞く（Alt+g） ----------
(define (ask-ym y m)
  (call-with-values
      (lambda ()
        (run-rofi (map (lambda (i) (format #f "~d-~2,'0d" y i)) (iota 12 1))
                  (list "-dmenu" "-sep" "|" "-format" "s" "-p" "移動先"
                        "-selected-row" (number->string (- m 1))
                        "-mesg" "例: 2027-3 / 2027/03 / 2027年3月 / 202703 / 2027 / 3"
                        "-theme-str" "window { width: 420px; } listview { lines: 12; }")))
    (lambda (code out)
      (and (= code 0) (parse-ym out y m)))))

;;; ---------- 1か月分を表示 ----------
(define (show y m)
  (let* ((evs   (events-for-year y))
         (start (days-from-civil y m 1))
         (grid-start (- start (weekday start)))   ; 日曜始まり
         (end   (- (apply days-from-civil (append (next-month y m) '(1))) 1))
         (cells (iota 42 grid-start))
         (header (map (lambda (n i)
                        (row (cond ((= i 0) (span color-jp n #t))
                                   ((= i 6) (span color-sat n #t))
                                   (else (string-append "<b>" n "</b>")))
                             #f))
                      weekday-names (iota 7)))
         (body (map (lambda (z)
                      (if (and (>= z start) (<= z end))
                          (row (day-cell z evs) #t)
                          (row " \n " #f)))
                    cells))
         (t (today))
         (sel (+ 7 (- (if (and (>= t start) (<= t end)) t start) grid-start)))
         (args (append
                (list "-dmenu" "-i" "-markup-rows" "-format" "i f" "-sep" "|"
                      "-p" (format #f "~d年 ~d月" y m)
                      "-mesg" (mesg y m evs)
                      "-selected-row" (number->string sel)
                      "-theme-str" theme
                      "-kb-custom-1" "Alt+Left"  "-kb-custom-2" "Alt+Right"
                      "-kb-custom-3" "Alt+Up"    "-kb-custom-4" "Alt+Down"
                      "-kb-custom-5" "Alt+t"     "-kb-custom-6" "Alt+g")
                (if (and (>= t start) (<= t end))
                    (list "-a" (number->string sel))   ; 今日を強調
                    '()))))
    (call-with-values (lambda () (run-rofi (append header body) args))
      (lambda (code out)
        (case code
          ((0)  (let* ((sp (or (string-index out #\space) (string-length out)))
                       (i  (string->number (substring out 0 sp)))
                       (typed (string-trim-both (substring out sp))))
                  (define (print-day z)
                    (format #t "~a~{ ~a~}~%" (fmt-date z "-")
                            (map third (events-on z evs))))
                  (cond ((typed-day typed start end)  ; 日の数字を入力した
                         => print-day)
                        ((and i (>= i 7))          ; 日付を選んだ
                         (print-day (+ grid-start (- i 7))))
                        ((parse-ym typed y m)       ; 年月を入力した
                         => (lambda (ym) (apply show ym)))
                        (else (show y m)))))
          ((10) (apply show (prev-month y m)))
          ((11) (apply show (next-month y m)))
          ((12) (show (- y 1) m))
          ((13) (show (+ y 1) m))
          ((14) (let ((c (civil-from-days (today)))) (show (first c) (second c))))
          ((15) (apply show (or (ask-ym y m) (list y m))))
          (else #f))))))          ; Esc などで終了

;;; ---------- 開始 ----------
(let* ((args (filter-map string->number (cdr (command-line))))
       (c (civil-from-days (today))))
  (if (= (length args) 2)
      (show (first args) (second args))
      (show (first c) (second c))))
