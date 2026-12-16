#!/usr/bin/env bash
{
    /usr/sbin/auditctl -l | awk '/^ *-w/ \
&&(/\/etc\/apparmor/ \
 ||/\/etc\/apparmor.d/) \
&&/ +-p *wa/ \
&&(/ key= *[!-~]* *$/||/ -k *[!-~]* *$/)'
}
