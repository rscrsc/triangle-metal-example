# dep.mk — include this from the end of your top-level Makefile, plus add target `$(OBJS): dep`
# Requires: POSIX sh, curl, tar, git, base64, xz, C++17 compiler, awk, sed, sha256sum/shasum/openssl

# TODO: support local pkg-config search with zsh's direnv

DEPFILE ?= dep.toml
DEPROOT ?= .dep
SRCROOT ?= .dep/src
WORKROOT ?= $(DEPROOT)/work
GENMK   ?= $(DEPROOT)/graph.mk
RESOLVER ?= .dep/dep_resolve
SYSROOT  ?= $(DEPROOT)/sysroot
LOCKSYNC ?= $(DEPROOT)/.locksync
CFLAGS += -I$(SYSROOT)/include
LDFLAGS += -L$(SYSROOT)/lib
RESOLVER_SRC  ?= .dep/dep_resolve.cpp
RESOLVER_SHA256 ?= 03690e23c6cf62db6e5cbc3ed9ad3498cf66c42ccf48454a835ae95b15147a41

SELF_MK := $(abspath $(lastword $(MAKEFILE_LIST)))

.PHONY: dep dep-clean dep-relock dep-graph print-dep embed-refresh check-resolver-hash update-resolver-hash deps-prune-sources

$(GENMK): $(DEPFILE) $(RESOLVER)
	@mkdir -p $(DEPROOT) $(SRCROOT) $(WORKROOT)
	@$(RESOLVER) \
	  --depfile $(DEPFILE) \
	  --srcroot $(SRCROOT) \
	  --workroot $(WORKROOT) \
	  --deproot $(DEPROOT) \
	  --out $(GENMK)
	@echo "[dep] generated $(GENMK) from $(DEPFILE)"

$(DEPROOT)/.locksync: $(GENMK) $(DEPFILE) 
	@mkdir -p $(DEPROOT)
	@echo "[dep] syncing lock"
	@$(MAKE) -f $(GENMK) all
	@touch $@

# Public targets

# Build all dep declared in dep.toml
dep: $(LOCKSYNC)

# Remove installed dep but keep downloaded tarballs
dep-clean:
	@rm -rf $(DEPROOT)/* || true
	@mkdir -p $(DEPROOT)

# Re-resolve versions and regenerate graph
dep-graph: $(GENMK)
	@true

# Convenience print
print-dep: $(GENMK)
	@$(MAKE) -f $(GENMK) list

deps-prune-sources: $(GENMK)
	@$(MAKE) -f $(GENMK) deps-prune-sources

# If the binary doesn't exist, build it; if the source doesn't exist, extract it from the payload in this file.
$(RESOLVER): $(RESOLVER_SRC)
	@mkdir -p $(dir $@)
	$(CXX) -std=c++17 -O2 -Wall -Wextra -pedantic -o $@ $<

$(RESOLVER_SRC):
	@mkdir -p $(dir $@)
	@echo "[dep] extracting embedded dep_resolve.cpp from dep.mk payload"
	@awk 'BEGIN{emit=0} \
	     /^# >>> BEGIN DEP_RESOLVE_CPP_BASE64_XZ >>>/{emit=1;next} \
	     /^# <<< END DEP_RESOLVE_CPP_BASE64_XZ <<</{emit=0;exit} \
	     emit{ if(substr($$0,1,2)=="# ") print substr($$0,3); }' \
	     $(SELF_MK) | base64 -d | xz -d > "$@"
	@{ printf "%s  %s\n" "$(RESOLVER_SHA256)" "$@"; } | sha256sum -c -

# ----- Embedded payload block (compressed+base64, each line commented) -----
# (payload lines auto-generated; do not edit by hand)
# >>> BEGIN DEP_RESOLVE_CPP_BASE64_XZ >>>
# /Td6WFoAAATm1rRGBMDSNeS8ASEBHAAAAAAAANPtKOvgXmMayl0AF+B8yGU3zQI/aup+OPcy4xEf
# kVFQaUJgqAR88cF6vKf5kCDFTApIrQ0W0YzQBUUAYgHVrWJ6ZgrxcZXpm1XRFQ9mNt1zadHZ6Iej
# X7U7Jd9QXXxnVCPhyF31hsC5fkK4oPDx7rXoarWy9HOCqQlLzdHyHiq8qHfd6jrUbBeHLwusTpIF
# DP2gsvUIBfMpryFl8ryAIKopKIFr6VIgqw46Df0+Eb4sKVudg6LUfFbOis5j7sQWZPBOO7vUiN2c
# w2UAA8SE9zsyj0oNt/yabOLu/tUcFRS3eHL5UGrrI6eCNs+Wf/SUaUEiw4gL5JcVAAtC0b7yzmL9
# v/BKz/Fythz2jphuxjxeqn6TUeh8l3XtJGM6lvCO/eYYPfPeh5wSnY7S+joK+iDu/H3qjseIW+MY
# iU9MQGaEAHKpADGsOwdM7kMsgMnFfdtdq2uregn/O0bJHp6WTjRYXEKNAdVK+8cAWEOhoZ5PXjM/
# WDLs7GQ0AJLrB62sIzuvW1uoZTArnfcSrfx5dkyAfdE56TflyqElqWXjLl89NETxu4+Rwc/A2bPF
# 1hunZDdBEAalkWGP9YxrNo0UN7K32cG9s0rnfAs5blAF/+EXxTYsTVyRN/ymedXqblt9bJZ7Cg4e
# mhIu22hanfQMsh/lgSkdL0YA5aeMK6v7DxO6E2YcF4fzoAMhcUiWZbiH6lE2WyBkKQFzlEB0G9AT
# Swkdl/dnEfUjcRVsrQo/M+FBA/Un1Z/MlrLQjFHy/2HOBO+okWS2fYYI/mc3PXhvHehgyzMqYgnp
# fG158gUQ2yi98WqRo8j8+F8O+jGlfd+OktVswPSfWhIJk90FW4PQk4rQaKNbnRBzoFoI4W/PoVed
# VHIEACQNribuLnNEx3aHJwikM4Vap+9/zMZepBCNtfNPGKH0ukSp9w0WqM/MlrkRFkixfqvnHO+V
# FtC2YmYEz1+/HroGhEG+n0MLeUR7Wb61+D0bQEK2fOBTs/tfOsy3DtsOfEVXj4WbsiOOnnUJ5+ip
# l1w5795TGuaobrz0aKjqTnCmDo2DhhlwpUT0mDiovEnDY8J0149AG8YuuexFzAoSa0abI00kArq5
# J3oBODA2nQ9w53qU6ys4/Z+ZBxJsH+6lF6+rs64nHwP+NYRpsfs5MlZg9CNfKjY5/aqSpp3tRva4
# V8BZFIDsZg7XmPnI+e+OUEEUQUq9GWidvL6/JjUrEYWpeCi/G2eC4mMnWVxrGs53zYjOyX/N6WSg
# J5oqnfg+Ko+dCRLB31wGpAmNjnd/uwstbUxUJkAfuyH94+MsUOhjiGmJoSsEvU3dNy1Vuwy/qkFH
# Bfu+jIQIVTyHY7DmOpcxpp0Bfiaw64I+HRscXKhUxLPodyppgRj4HZBXaQxYDeB5t5aND8r5byDR
# Maw9ccbJDBxA/fN3zcfZSp6O008f4nmxjSzs/SOSbtlYwTujzbifbAdZ7mTv7A3Q0cAvj3jRqZDp
# SW94VKhw7+vy5AaNURuCLxab7zCNB2T6HuX40ODhiZ54W4ON0CLDb+6o2OG8UnUoXYZyF1QlCXWl
# CbS2loRRCvMsNxPmNwseapc3RRJJn8SmQ6B6w7t0PNT/28M+G0ir40WYbRteGDm7Ff7QCB2Bz50s
# 3FITKOpvy7To5+HkApbwmgEEvpeapDfAsTHDiY17nLh5wdypAOaZGgbHxmzNtIHWZ26megkl1wqd
# YWOU6afkqwVnT6DFy/9JeJeyJoFOk9/k7SDKHa1/dw/zortbg3L4CPR6sldrXOzvxym40jtiY0YC
# w4Y8CoJiESSUNbtbXxQgmDTMx0imO/PB1mGZ/nU3k8uKBn6b0ku0B6ljhWNpXOp+vWQyRUdyo3YT
# 8qipGNRyN4AifK9lpea/4OzMGzvzeqBGDKuglV5ZFOeg/hzrOBqjPVCPpb4dQVV9gV7nYCVH+S++
# O4Dc859+5no1XrKom7LagBfLvn24dgH4QWSJ9yAROQ7rQm0nPoG/RmqmldUG8v1hiISu6O/Hft8E
# DxpPgRq+E+DyOo2QsgffiSHTcceQZLLYnonWn1D+lFjeFvH7oTIj8W5imQe0ogqMDAz/TEY0Hq30
# 2GgJes7YITWXKaR9KeREEY/PfVWCs/tbJbuIt9FL6+RSK37YnZQ8X4CdgGenGKf2nTx6BUwEyzVf
# YIaGiy5mTJjSs2hUQJp0oFrWevzzDQRiq5zid2hql9hGXu5lJcwnjFxEwcmLRW8BKKB2CuackefT
# 8Fv29vrywCZ+ToU64hXHTayFY5OGUGzAG5dVrdCCuCUGWRH9xRzX0p244Y8q0Ws0TC+dF5kAkPOM
# TiXDMCepaMEWh25l6dtVDb86WhtVQpxhcECVE9JD54sqtwRsVCcWrbp4gHNd3GooMK6tZd7SdkLH
# my5KY5Jx2o4DlQTBV+wAC0eg51Ik3XOFHqC2dYt9F+8nozQo7GOYbTrBRQl6xakuSLtSsDMAWe6O
# M50TvnXckOlPel0Ru6MV6N79zv1gVDh7klBsakYRtA5bTum6dgfBG46BHWoG1X84uNMjPpSWcyZm
# AqLD+0wnVM/eA7hIio6X0mQ34360EpDKIIN3W4whdEFfiyWqg10oAQp1Qodh5Zg0WnyGS5AprbVD
# nJipmfWQ4D4JaPQngSjMk1rE3C/TQ6exAo1h0px7EbuBJCjUKAVy8f3S+mJHs+ABGbWPAAS/JAya
# cPzo7MCgv+427Ov9zdMd2glIQ2ZJLmFZk12WivW8Wnd6WtjUKzd11Ij17sye96Mt4QE0mISbGkkB
# voDVnaSCxzbrBHUHm33hzc5B9SmELOBrQ1OT746Rg3v+Y/0bB7J5dyqp8nWiVotifbME8PlBVbAk
# LcUodpwLTtJUWhU4B6yPUB55FC5RIIjfLzmC5igwGo9Rx3pt+xal20C2icGb/BEfZyn/c0kYjkAe
# SUT+QspbNpGm5gRCvkq7GAsk/ZVtmOOsNAmqpcmNNZwVFKU7Fivy03tlsliXWNg+Fj1KagLaMuhn
# U/4p/gkj1GkJU5STDYOT5+d1aqMKSZB5GEXlAh0y/ghxJBzrDUZId6sXDAGBye+NRd4dvzf7VWNX
# qsvTQLGLG/jYTc2xaeNcNdPm1vFOlnWX8+ZCk1QT6YFw9vNLvwXOZ98FWnbb2Vk3t6VCPxrJeRLn
# mOx83nR+5pokz0rO9gN9d21rnX1iqmXCntdTvt2eKZ1UNItIgANnPt2XUuN9G0NaWBJN+BAOAB/i
# 2/WX71X6nM8+VZTo9P+3DSOZHj3Pps/7qAWzrpLc0y+dEgJ073sUvDRo7dTArK05BiSoPO7S/Txl
# kY4ETrpQQzwmdzYQVeVxo3dSkts+ye0ALsH/XnFdXKbCGaXUQJyN2xGlxhnmg52CfJCbt3uEJLDW
# uWg4FWgwPcPFN4t8Gx4G1JokFILtvZHLQC9Sz2KvIkifCtRdNpovJl4LyADPyb18jp7veNYXjMrx
# uC9EE0I2HOrOHt4If+HlDeRVZHgImIdu0tkGtN+nMTVlVrcNS9yzljVXOVIAaIHGUWjVpZw6aoPU
# 4EvJwo5VbNKbH7+AmbdjOOExIc0TKPtYnnhSKtE+XLJn+o7d6xKibdWEGSb7g2MtGpZFBeMyqu1G
# qHvI1MvpaeAa4t9OzNeHMlnXo01oEwWVIoarx1pZu2FN19k3T1adQrw4Fyw0bbQr5Ttu2tX5W8Yj
# zf0+r1vMhMCVIr5XGKfEHR9+wxoqzXj4ng7EqZunZGat+GJfE7go/N1JRJblTGPRr8gI6gZDj5jv
# LkSVo8TW/rJPY4uF8kTjf16JmDmEocIde3A4UVhSKJCov9BsPXGlJ1kNehGfHbnNMmBuoC/WC6vI
# Zb9R9cpHHqfKZnna5YgG4PAqg59qvAxngDBH02J9qTpiPUAfjoYOyt8c86hLSmfj9AJRObQaGna/
# LRtSM07KKensogz/Wz2IBiH2+sarjWilBYl/JLD01Fi1EL0kVP2njzNcpq4FbAoUQu4BOG/fQahl
# grQqa47SBjRN5F/4ZpM8xzUK7Tzi51AJ4YhJJlYWLqu7eq0N/yON+t2yh3sy/lZeD2eShDxBQk7b
# TMasQIdbTqclNfQkUDJ0/zTkFhGgWza+80nMr8fELXdsm4+gDG9llTw8TkXwyq4cpfcj/n/8tjl6
# rDaJ34caLaP+6YD5ItCo9iTibAlPV1GQXvovODiobRVt3kE8qgrXE9Y48xxHcqkmC/AoamSo4A5G
# LtNFC9oLG5aBCCpfqRs0HsmdiNUwtXZbJ+N/pinvFjdPwIhCSnh3G6BONbTxeTLn7m2oHtc0CJ7W
# hbYL0hM5jiW/jIwqOzVpQkEkmjWLeZfaujrWSkl8jp6ltzAgCwamhhQcOep4OEHVa2f7rWgtcYg+
# +z9pT4YdIsTLRypxA+smsEhhDLjRLXOuZTIzkyAoXTEG+5h4IZuSVcmLXTDlXalUk5eHPzvbY13o
# o260ydA6OHvjWr9EC0P4pXs0rH/w8WISqkFy8bd2Qbkcf1XHB0u1TfNKh5ViPXkaIMK5lSi86H9m
# 97NfJVda5zwBhnQBh3l9Qs7BRuqNeJWlI7/nAlLv5wiUGPNz4VHS1WpK2Ez4LpdKg8jVe/HiRybr
# wDqjnPS97+oUTWCIAlzh3urvgZ2IMLczjAT7cSNVX7Ci8FLSFhUpGne0VjukSc4McxYNJgHbj7N3
# UCB1g0C+UJchP5Jtcaz3u7zfvrGjj9RAKI8d+cCuBvZXxanMUpvagH9Tsbwh7n31SuNO0SRSWoY6
# jA+RqiH4K/Eqi1KfsPPaKlVWn3fxotjpZoOfstISvf3TuvlGefcHaCKvzXHhbHI1pQqeab2/0MKu
# OpVf6KkE08OMNAdqtSWYtCpM8wjyHPznLWX+JdkCPewIK6mE2Vof8mo0u9/HmUMRIrdtHU98yvgV
# TM5HNr5GssQxACr2TVK3mKWBlXZmrRtxywuzlBXUEb0qI5xTv9DJQqCu15EVMxWwM8xQGBrj+Xtc
# EOMVtQjj4Ry3hVSuoI+iB8UEp3eN7iMiXIIw/ElDaxS8XEGOsv6Cv86EX35tNki4Iz7+GWz1/tnh
# wwyzMZ9eQEpurZLNKlT+Ty0gtm63T8z9+o/6A1p7dOKe+kLPCF/1chBJv5HxaNVQnw9+AWZhVBIC
# aaWCHzmuHxg/D1GCWowD/U4NcAsNgaxCH4Wq6N/9AIRPugKV74VlsfqIeA4w520SN+mJFmLPjAQI
# 4u8+CKrq7Ha8sGxMg+ew8PfpanvkIfoQUot4kOePDgfhpBKuRwrAhwpjHtDaUQTlH+P1+hQ6bfgN
# nSyp4qodyuI9ILuHmMwl+A2aO1I4cKHhg2LniZxDqJIVA7BVx47hlsvyYKuBtiDXdGZTchmi7Aud
# 7tFX8HiL3QffekWIshvhRIkuhWlpeiOwW2Hck397zTERN/fQyiK6KgDBstggfkvZFITO2llUmOrc
# Bl0NzQcVhlXgmG2Kppim+kE7n7OnR5c8DC1WEKASLa8ka2mLcprxsT+iaLKchMS6BDAxrIeOxVLU
# n+Km8diMPK4hPWAaXNxwXJ3YAHNF2i6etUzLugayYLq40ZVtSWuzMap9Zk76ebyZberTjmTONiad
# ElknIZIvbx1KaBJ1EuB5ovtWgQYDvmkTaUnz1QN8NOMjyAglQPg1OZ0B3XmIjlLBQTr+7bbqRiNs
# KfxUtA51PU5V+6EwgT6LfbMsLy1Ld3LxfNQYLNELc7CnAa/+XGjLoa0/oCrr55Axmd2+w/VQh6cl
# 7UqsJXhbIiSl54N2gaIszgfZvGYSLwAHtw2E3oifNHj4IDkBZFzCxPIvxrAsCh5Fpj1wHfsU2h9p
# R0RwSas1IB1vZaQdLNXQ1vHvg9xHOhetcV8WJ/gv3U1PikVgm9gcnGY/a6uHl87FBfE/6Yy0Vy3X
# f33jKWkILKLE19YvPPd1jCl7kw4jycwiwRJL7jqEiUwVFFTF15dok4igGUCsvMtmgyJ3YfsvEajB
# pck1phdSUrZcbGK2PqfcKivdWxxXfF7tJzyyqQ6vrJ4BMhr5DVO6lNkLWb89LROjgmrjsQyhY7Bp
# cKq4R5dgPeSaVi32r5fZ3vBSvCUjQ3A5HLi70AR7WffkKt/aDL1dAb/TUARbZX6Woh5zk/xODcLq
# qs+GC5R8G84TWXCL6h+/1+YBD4z12gvGB+FwnOYWud9Cnibt37ctcKyr4X3WEAyAFcKhFvsujmM4
# iwJfE7sEQiTpKJoKWjd6JSazOhz0JKO7hFBTYmqcqog6NBIGBWhQtq7bPrjhboJ1FkJqWGxhliur
# pW6tmDMqssLfXbXATLXxnyEceXTQrreCePydlO3ajH8sR6nnZX5o4ABfxWr5DLE9eotLXHo2AdUU
# QQAv3hGAsMRUpN9881JXcRRBF4Oj58w6+lgsktNdFRaB4yJL4uAjmFksDElMacdDGEfO1EOcfYiw
# skUg7FdLl2QSE04tHZAhF5sHC9gg4YJfZMWcf9RW1MKwkiaCgnzYRR08yjcnoYAogCi/TiZi7KHn
# btCEvriIUqFX6kams1wjnApb2+NKR3+hLyOWxTiccl/Q852m6feHjSWzpjOaIVgQDZDP6EMGuWXe
# FO5niBY7KjcpCzAPL/zy2cDs5kinu3fjsQIp7RppQc2E6Mg4vpjqax+BKFp6022IQDs+a7SVzBdB
# lLVGLh+7DCdhIx1/nza+cnRe+RTNjPX/8JT4C7F+Lmz0yp3spNTLL75TF429Y8Bl0SNduvM21N5r
# Xq4P2LjaVcX4ojZvTwkQUmb4hGl/NL5SE9im4rGzLbtVeUGGuCduRCWVZzireszOTIo120whbKNJ
# qWy95tNzORO8Hlrkt9pwMfkbHtfwGuVIVSloo8CRTWroTuGclOabv1MaGOJtGkzY17Uv66IbzLzc
# ZW1yK+xkXD40f49brz4E9U+ScIdSLVITWEaZ7Db1GvHyBeoQdv02S/dgiKBOohrfOA/pLmzCTFVf
# 9z0cG4pw/jDMaCJbs++69H6vxInYcebVpRucYj++rxmP27/e818s/ZxN1NBy4XBt45fAnA/kDqU7
# EbltV4uKnnapQ2Ym6YrHBDfeT+xKSU3CLAnA96aSUiDjWnXHsYV0gVpYcl/6jpDSkoXeiRqW3zet
# qrrN8JdlOlX3VYqG4TY9LLMF1nemQ/EaTW/wynFEeKyBymbEa+oGTmB6T3I7x/uosC6dVQt4Xxnh
# Bk+RZe63TuG//7hpS7x5lZBSbPOlrp1vWRh4bhhJwvcZvTatE31VKoXrJVuMu0QCbSbmIELDQFcd
# 4m55aB59+rYPu9ExoemGvDb3FCkDDzDImy6gWJBaVaKjTn2MojFIphO+MZQQ1bOloe64EbKBV2X7
# oitJB0roBY7Fj6kSxNIRmSDWOy2xTi2b50ZpjIrS81mmbRM7YDBCcJxbMuPyXVCZwfsBlaAsKkL9
# TV7I931H/xXcXEUs/zgScE/WUOYqEnfHC+YAJBrGW5Fb6ZVgBsgUWMPhJVKOCGEO+O1W+6ZQ9CNo
# GTBhn/Tt1/jeyLrU5X08j3sL1UZgdBlXsVUsZfa37nnn+xU0FhIgZJy2tDc3UyX/+OZU6gqyFZLx
# yI9x186jpp/FgD0osyWuWVe9m5xPHjtBo2hwzOMf5VS6hhQp8cDd1wGAiSJ/ZKnDKZVBMeC0Pysd
# sucQoD++nmVtWoYLCRIf4JcJTQGFbmU8q0/BzM+2GtBIYaPtiOjAu3gRwhhbZrSbynaMl8xH8U5w
# XxAYLtN6lSk4HofMutALPuPuowRmJNf2gphfukliQdEE73DVlry5iYVOay/cMOrJe/lprdEqx1Yi
# za6yMHBSASvvYmVJpLuj+qtCF+IcFKIia5SvOwW0jQBNvVzbrqxbyPL45JNQ1xto/U+Q4Yzm0w/w
# uoe6kJEzGIbPSHizfrEv/kPY8Z1og+iEb6qQap4MsZoHp/fn33ahSWFQSaELNoBb4GftJoKkV+an
# sLM6NqRzzlXGNPCPglgZZzKulCxRDq4f/gNBJ+mTCV0LgOHYQqSKER1elizNf3exYRFtI4VpXdd6
# dHQk2fZyl4TnoEH9jBN3JlfHxEtXFPggT0Xj5udPPqVOeVyFiGDirBl7NYn8YMRunqSfVOLydgZH
# jH6+iuqmOUEcEw5hMrhGENvLKOF9dAulFy8mvnzhYRUp8Rnh8CBnhAGxMCDmwiXy9/I/wFt9UPm5
# EAdKu6gLMTET7J6QPHqB5wGyOZAfDzKc3ewnkFCX5w1peK+ThTjSRYmwDa1QD3kHRrXc8f6Is5O4
# fr4s7JfIqigJIwkg5yoc0PCwAkHZ9+SnrNqUTT9v1JgngdGTHR5VHnGVDpVycDYNRj1BPYLiGk2C
# uOWylyAc00fEjRuGo631P3onAyqYndjsOXmasMzyIEubrnTdBdbtnFXgcOWOhtz4K8Ts4+7tC5Q9
# iSICiCkLeh6XQJQLAG8Y+WJqJD9YE+npVYl42HIWgWMJw4KL0FZemoGmpHtl4s+hHxoN+1guVX50
# fOVloViNkn+mmj+k+3OPdaLL0zFsrVg1FCKurpYKMInYp5M8EHXTf/uKMkVOBF0v6mmxj0Sf+NSh
# odtjFI6AqieMWuAoMBn/FeqBjL9hF+2egM5iR/wpCE6iSaJOZv3BY27olO24QekKwGR4MaowOHmR
# 4WnN56iL8kD0LOsXqZTdkEdH+SsOTXj9jxLmG57FZUIF1haGmQqkLDg1nXGH6D9tKLwtA88abkGc
# Us5OizR+1Om4QIq9gpbYfwERHjoXg9myGrZTRIjTw8fDCJbZiXFJgoQHvQ/MR27r9zUuaPQ2e7eo
# jufE7+Mk/OE9VZbfjzePKeHfx+HBWmNS8G6NO+/+T+eo3iPUgq/RZ2MopAIasmuGxpqH6eeh3gnP
# 8s0W2hTQWzsWZX+ul+RCQ42W4qLIp9Y5G/cNEmIHXhOE/mEMW5Ou+UpR7gpHNmxN/ynUH0ret1a1
# 0yr2O9aZXNXrZpdG8ByLx5biBzyRjycdq+dSqcut5HTSqUtcn4qUFkYeHFrE5m45r16jMrDT5pve
# 2SQvwzkSZR2+74CcBUUt4fH6AyhD4EVQIAamchtaZ0JawNurmawvW6jmhBmxXiJOsR/dAG3XeDP8
# GCCxK6RG4iLFySDSeAjD3I5rCcLuSwzWXKK1J2pyUhQjjBETPwliFLSexNAHz0b9GoOjX7oVcbKP
# AAAAPMzqLIZj0uwAAe415LwBAIN5mAqxxGf7AgAAAAAEWVo=
# <<< END DEP_RESOLVE_CPP_BASE64_XZ <<<
# --------------------------------------------------------------------------

embed-refresh: $(RESOLVER_SRC)
	@echo "[dep] refreshing embedded payload in dep.mk from $(RESOLVER_SRC)"
	@tmp=$$(mktemp); \
	xz -9ekc $(RESOLVER_SRC) | base64 --wrap 76 | sed 's/^/# /' > $$tmp; \
	headfile=$$(mktemp); tailfile=$$(mktemp); \
	sed -n '1,/^# >>> BEGIN DEP_RESOLVE_CPP_BASE64_XZ >>>/p' $(SELF_MK) > $$headfile; \
	sed -n '/^# <<< END DEP_RESOLVE_CPP_BASE64_XZ <<</,$$p' $(SELF_MK) > $$tailfile; \
	cat $$headfile $$tmp $$tailfile > $(SELF_MK).new; \
	mv "$(SELF_MK).new" "$(SELF_MK)" && rm -f "$$tmp $$headfile $$tailfile"
	@$(MAKE) -f "$(SELF_MK)" update-resolver-hash

define GET_SHA256
( command -v sha256sum >/dev/null 2>&1 && sha256sum "$(RESOLVER_SRC)" | awk '{print $$1}' ) \
|| ( command -v shasum     >/dev/null 2>&1 && shasum -a 256 "$(RESOLVER_SRC)" | awk '{print $$1}' ) \
|| ( command -v openssl    >/dev/null 2>&1 && openssl dgst -sha256 -r "$(RESOLVER_SRC)" | awk '{print $$1}' )
endef

check-resolver-hash: $(RESOLVER_SRC)
	@want=$$(awk '/^[[:space:]]*RESOLVER_SHA256[[:space:]]*\?=/ {print $$3}' "$(SELF_MK)"); \
	cur=$$($(GET_SHA256)); \
	test -n "$$want" || { echo "[dep] No RESOLVER_SHA256 set in $(SELF_MK)"; exit 2; } ; \
	if [ "$$cur" = "$$want" ]; then \
	  echo "[dep] hash OK: $$cur"; \
	else \
	  echo "[dep] hash MISMATCH:"; echo "  want: $$want"; echo "  got : $$cur"; \
	  exit 1; \
	fi

update-resolver-hash: $(RESOLVER_SRC)
	@h=$$($(GET_SHA256)); \
	test -n "$$h" || { echo "[dep] ERROR: no SHA-256 tool found"; exit 1; } ; \
	echo "[dep] updating RESOLVER_SHA256 => $$h"; \
	awk -v H="$$h" 'BEGIN{done=0} \
		/^[[:space:]]*RESOLVER_SHA256[[:space:]]*\?=/ { sub(/=.*/,"= " H); done=1 } \
		{ print } \
		END { if(!done) print "RESOLVER_SHA256 ?= " H }' "$(SELF_MK)" > "$(SELF_MK).new" && \
	mv "$(SELF_MK).new" "$(SELF_MK)"
