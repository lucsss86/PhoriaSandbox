#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#include "../bridge/advisor.h"
int main(int argc,char**argv){if(argc!=2)return 2;Advisor a={0};char error[1024]={0};if(!advisor_start_diagnostic(&a,argv[1],error,sizeof(error))){fprintf(stderr,"%s\n",error);return 3;}char names[4096]={0};advisor_names(&a,names,4096);printf("%s",names);float frames[1024],pose[1664],audit[16];int n=advisor_frames(&a,frames);if(n!=20)return 4;for(int i=0;i<n;i++){memcpy(pose+i*13,frames+i*8,7*sizeof(float));memset(pose+i*13+7,0,6*sizeof(float));}if(!advisor_place(&a,pose,n))return 5;float h[]={0,1,1},v[]={0,0,-4};if(advisor_eval(&a,h,v,1,12,audit)!=16)return 6;printf("audit support=%f margin=%f flags=%f\n",audit[0],audit[1],audit[7]);if(!advisor_recover(&a))return 7;for(int i=0;i<20;i++)if(advisor_eval(&a,h,v,0,12,audit)!=16)return 8;printf("post recover audit=%f\n",audit[6]);advisor_close(&a);return 0;}
