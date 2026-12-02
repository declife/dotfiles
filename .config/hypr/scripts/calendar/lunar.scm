#!/usr/bin/env -S guile --no-auto-compile -s
!#
;;; 今天的农历日期（例: 十月廿四）
;;; 使用: guile lunar.scm            → 今天
;;;       guile lunar.scm 20261202   → 指定日期
;;; 需要和 holidays.scm 放在同一个文件夹。

(load (string-append (dirname (current-filename)) "/holidays.scm"))

(define (target-days args)
  (if (null? args)
      (let ((t (localtime (current-time))))
        (days-from-civil (+ 1900 (tm:year t)) (+ 1 (tm:mon t)) (tm:mday t)))
      (let ((n (string->number (car args))))
        (and n (= (string-length (car args)) 8)
             (days-from-civil (quotient n 10000)
                              (remainder (quotient n 100) 100)
                              (remainder n 100))))))

(let* ((z (target-days (cdr (command-line))))
       (l (and z (days->lunar z))))
  (if l
      (format #t "~a~a~%" (lunar-month-name (cadr l) (cadddr l)) (lunar-day-name (caddr l)))
      (begin (display "日期无效（格式: YYYYMMDD，范围 1900-01-31〜2099 年）\n"
                      (current-error-port))
             (exit 1))))
