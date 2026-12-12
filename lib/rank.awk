# 对相邻两天都入样的模型计算增量得分
BEGIN { FS=OFS="\t" }
{ idx[NR]=$1; d[NR]=$2>0?$2:0; l[NR]=$3>0?$3:0
  if(d[NR]>md) md=d[NR]; if(l[NR]>ml) ml=l[NR] }
END { for(i=1;i<=NR;i++)
  printf "%s\t%.2f\n",idx[i],(md?60*d[i]/md:0)+(ml?40*l[i]/ml:0) }
