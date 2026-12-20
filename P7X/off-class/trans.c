/* transpose function of 32 x 32*/
void transpose_32x32(int M, int N, int A[N][M], int B[M][N]) {
    /* Your Code Here [1/3] */
    int temp0, temp1, temp2, temp3, temp4, temp5, temp6, temp7;
    for(int i = 0; i < N;i += 8){
        for(int j = 0; j < M; j += 8){
            for(int x = 0; x < 8; x++){
                temp0 = A[i + x][j + 0];
                temp1 = A[i + x][j + 1];
                temp2 = A[i + x][j + 2];
                temp3 = A[i + x][j + 3];
                temp4 = A[i + x][j + 4];
                temp5 = A[i + x][j + 5];
                temp6 = A[i + x][j + 6];
                temp7 = A[i + x][j + 7];
                B[j + 0][i + x] = temp0;
                B[j + 1][i + x] = temp1;
                B[j + 2][i + x] = temp2;
                B[j + 3][i + x] = temp3;
                B[j + 4][i + x] = temp4;
                B[j + 5][i + x] = temp5;
                B[j + 6][i + x] = temp6;
                B[j + 7][i + x] = temp7;
            }
        }
    }
}

/* transpose function of 64 x 64*/
void transpose_64x64(int M, int N, int A[N][M], int B[M][N]) {
    /* Your Code Here [2/3] */
    int temp0, temp1, temp2, temp3, temp4, temp5, temp6, temp7;
    for(int i = 0; i < N;i += 8){
        for(int j = 0; j < M; j += 8){
            for(int x = 0; x < 4; x++){
                temp0 = A[i + x][j + 0];
                temp1 = A[i + x][j + 1];
                temp2 = A[i + x][j + 2];
                temp3 = A[i + x][j + 3];
                temp4 = A[i + x][j + 4];
                temp5 = A[i + x][j + 5];
                temp6 = A[i + x][j + 6];
                temp7 = A[i + x][j + 7];

                B[j + 0][i + x] = temp0;
                B[j + 1][i + x] = temp1;
                B[j + 2][i + x] = temp2;
                B[j + 3][i + x] = temp3;

                B[j + 3][i + x +4] = temp4;
                B[j + 2][i + x +4] = temp5;
                B[j + 1][i + x +4] = temp6;
                B[j + 0][i + x +4] = temp7;//倒装
            }

            for(int y = 0; y <4; y++){
                temp0 = A[i +4][j + 3 - y];
                temp1 = A[i +5][j + 3 - y];
                temp2 = A[i +6][j + 3 - y];
                temp3 = A[i +7][j + 3 - y];

                temp4 = A[i +4][j +4 + y];
                temp5 = A[i +5][j +4 + y];
                temp6 = A[i +6][j +4 + y];
                temp7 = A[i +7][j +4 + y];

                B[j +4 + y][i +0] = B[j +3 - y][i +4];
                B[j +4 + y][i +1] = B[j +3 - y][i +5];
                B[j +4 + y][i +2] = B[j +3 - y][i +6];
                B[j +4 + y][i +3] = B[j +3 - y][i +7];

                B[j + y +4][i +4] = temp4;
                B[j + y +4][i +5] = temp5;
                B[j + y +4][i +6] = temp6;
                B[j + y +4][i +7] = temp7;
                B[j +3 - y][i +4] = temp0;
                B[j +3 - y][i +5] = temp1;
                B[j +3 - y][i +6] = temp2;
                B[j +3 - y][i +7] = temp3;
            }
        }
    }
}

/* transpose function of 61 x 67*/
void transpose_61x67(int M, int N, int A[N][M], int B[M][N]) {
    /* Your Code Here [3/3] */
    int temp;
    for(int i = 0; i < N; i += 16){
        for(int j = 0; j < M; j += 16){
            for(int x = i; x < i + 16 && x < N; x++){
                for(int y = j; y < j + 16 && y < M; y++){
                    temp = A[x][y];
                    B[y][x] = temp;
                }
            }
        }
    }
}
    