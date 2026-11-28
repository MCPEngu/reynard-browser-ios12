#import <Foundation/Foundation.h>

#include <dispatch/dispatch.h>
#include <dlfcn.h>
#include <pthread.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdlib.h>

typedef __attribute__((swiftcall)) void (*ReynardDeinitWorkFn)(void *object);
typedef __attribute__((swiftcall)) void (*ReynardDeinitOnExecutorFn)(
    void *object,
    ReynardDeinitWorkFn work,
    void *executorIdentity,
    void *executorWitness,
    size_t flags);

struct ReynardDeinitWorkContext {
  void *object;
  ReynardDeinitWorkFn work;
};

static void reynard_run_deinit_work(void *rawCtx) {
  struct ReynardDeinitWorkContext *ctx = (struct ReynardDeinitWorkContext *)rawCtx;
  ReynardDeinitWorkFn work = ctx->work;
  void *object = ctx->object;
  free(ctx);
  work(object);
}

__attribute__((visibility("hidden")))
__attribute__((swiftcall))
void swift_task_deinitOnExecutor(void *object,
                                 ReynardDeinitWorkFn work,
                                 void *executorIdentity,
                                 void *executorWitness,
                                 size_t flags) {
  static ReynardDeinitOnExecutorFn realImpl = NULL;
  static dispatch_once_t onceToken;
  dispatch_once(&onceToken, ^{
    realImpl = (ReynardDeinitOnExecutorFn)dlsym(RTLD_NEXT, "swift_task_deinitOnExecutor");
  });
  if (realImpl != NULL) {
    realImpl(object, work, executorIdentity, executorWitness, flags);
    return;
  }
  if (pthread_main_np() != 0 || (executorIdentity == NULL && executorWitness == NULL)) {
    work(object);
    return;
  }
  struct ReynardDeinitWorkContext *ctx =
      (struct ReynardDeinitWorkContext *)malloc(sizeof(struct ReynardDeinitWorkContext));
  if (!ctx) {
    work(object);
    return;
  }
  ctx->object = object;
  ctx->work = work;
  dispatch_async_f(dispatch_get_main_queue(), ctx, reynard_run_deinit_work);
}

typedef bool (*ReynardIsStackAllocationSafeFn)(size_t byteCount, size_t alignment);

__attribute__((visibility("hidden")))
bool swift_stdlib_isStackAllocationSafe(size_t byteCount, size_t alignment) {
  static ReynardIsStackAllocationSafeFn realImpl = NULL;
  static dispatch_once_t onceToken;
  dispatch_once(&onceToken, ^{
    realImpl = (ReynardIsStackAllocationSafeFn)dlsym(RTLD_NEXT, "swift_stdlib_isStackAllocationSafe");
  });
  if (realImpl != NULL) {
    return realImpl(byteCount, alignment);
  }
  return false;
}

typedef __attribute__((swiftcall)) void (*ReynardWillThrowTypedFn)(
    void *value, const void *type, const void *errorConformance);

__attribute__((visibility("hidden")))
__attribute__((swiftcall))
void swift_willThrowTypedImpl(void *value, const void *type, const void *errorConformance) {
  static ReynardWillThrowTypedFn realImpl = NULL;
  static dispatch_once_t onceToken;
  dispatch_once(&onceToken, ^{
    realImpl = (ReynardWillThrowTypedFn)dlsym(RTLD_NEXT, "swift_willThrowTypedImpl");
  });
  if (realImpl != NULL) {
    realImpl(value, type, errorConformance);
  }
}
